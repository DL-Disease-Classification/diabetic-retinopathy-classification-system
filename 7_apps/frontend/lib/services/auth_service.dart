import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart' show kIsWeb;

import 'link_service.dart';

/// All sign-in / sign-up logic in one place.
///
/// Firestore layout:
///   users/{uid} = {
///     name, email,
///     role: 'patient' | 'doctor' | null,   (null = not chosen yet)
///     verified: bool,                      (doctors start false)
///     specialty, workplace, licenseNo,     (doctors only)
///     createdAt
///   }
class AuthService {
  static final _auth = FirebaseAuth.instance;
  static final _db = FirebaseFirestore.instance;

  static User? get currentUser => _auth.currentUser;
  static Stream<User?> authChanges() => _auth.authStateChanges();

  static DocumentReference<Map<String, dynamic>> userDoc(String uid) =>
      _db.collection('users').doc(uid);

  // ---------- Email ----------
  static Future<void> signInWithEmail(String email, String password) async {
    await _auth.signInWithEmailAndPassword(email: email.trim(), password: password);
  }

  static Future<void> registerWithEmail({
    required String name,
    required String email,
    required String password,
  }) async {
    final cred = await _auth.createUserWithEmailAndPassword(
        email: email.trim(), password: password);
    await cred.user!.updateDisplayName(name.trim());
    await _ensureUserDoc(cred.user!, name: name.trim());
  }

  static Future<void> sendPasswordReset(String email) =>
      _auth.sendPasswordResetEmail(email: email.trim());

  // ---------- Google ----------
  /// Uses Firebase's own Google flow (no extra setup beyond SHA-1).
  static Future<void> signInWithGoogle() async {
    final provider = GoogleAuthProvider()..addScope('email');
    // The web opens Google in a popup window; phones use the native flow.
    final cred = kIsWeb
        ? await _auth.signInWithPopup(provider)
        : await _auth.signInWithProvider(provider);
    await _ensureUserDoc(cred.user!);
  }

  // ---------- Role ----------
  static Future<void> choosePatient() async {
    final u = _auth.currentUser!;
    await _ensureUserDoc(u);
    await userDoc(u.uid).update({'role': 'patient', 'verified': true});
    // Give the new patient their code (P-XXXXXX) for linking with doctors.
    // If this fails (e.g. no internet) the Profile page creates it later.
    try {
      await LinkService.ensurePatientCode(u.displayName ?? '');
    } catch (_) {}
  }

  static Future<void> submitDoctor({
    required String specialty,
    required String workplace,
    required String licenseNo,
  }) async {
    final u = _auth.currentUser!;
    await _ensureUserDoc(u);
    await userDoc(u.uid).update({
      'role': 'doctor',
      'verified': false, // an admin sets this to true from the Firebase console
      'specialty': specialty.trim(),
      'workplace': workplace.trim(),
      'licenseNo': licenseNo.trim(),
    });
  }

  // ---------- Invite code (no email) ----------
  /// For patients whose doctor created a profile for them. Signs in without
  /// email (Firebase anonymous sign-in), then claims the profile with the
  /// invite code + phone number. If the code or phone is wrong, the empty
  /// account is removed again.
  static Future<ClaimResult> signInWithInvite(String code, String phone) async {
    final cred = await _auth.signInAnonymously();
    final u = cred.user!;
    try {
      await _ensureUserDoc(u, name: '');
      return await LinkService.claimInvite(code, phone, newAccount: true);
    } catch (e) {
      try {
        await userDoc(u.uid).delete();
        await u.delete();
      } catch (_) {
        await _auth.signOut();
      }
      rethrow;
    }
  }

  /// True for accounts made with an invite code that have no email or Google yet.
  static bool get isGuest => _auth.currentUser?.isAnonymous ?? false;

  /// Keeps the same account (same uid, same data) but adds Google to it,
  /// so the patient can sign in again on another phone.
  static Future<void> protectWithGoogle() async {
    final provider = GoogleAuthProvider()..addScope('email');
    final user = _auth.currentUser!;
    final cred = kIsWeb
        ? await user.linkWithPopup(provider)
        : await user.linkWithProvider(provider);
    await userDoc(cred.user!.uid).update({'email': cred.user!.email ?? ''});
  }

  static Future<void> protectWithEmail(String email, String password) async {
    final cred = await _auth.currentUser!.linkWithCredential(
        EmailAuthProvider.credential(email: email.trim(), password: password));
    await userDoc(cred.user!.uid).update({'email': email.trim()});
  }

  static Future<void> signOut() => _auth.signOut();

  /// A rejected doctor fixes their details and asks to be reviewed again.
  /// Only possible while not verified (the rules lock the license after).
  static Future<void> resubmitDoctor({
    required String licenseNo,
    required String specialty,
    required String workplace,
  }) =>
      userDoc(_auth.currentUser!.uid).update({
        'licenseNo': licenseNo.trim(),
        'specialty': specialty.trim(),
        'workplace': workplace.trim(),
        'rejected': false,
        'rejectReason': FieldValue.delete(),
      });

  // ---------- Remember me (web only) ----------
  /// Web: [remember] keeps the login after the browser closes; otherwise it
  /// ends with the browser window (for shared clinic computers).
  /// Phones always stay signed in, so this does nothing there.
  static Future<void> setRemember(bool remember) async {
    if (!kIsWeb) return;
    await _auth.setPersistence(remember ? Persistence.LOCAL : Persistence.SESSION);
  }

  // ---------- Account ----------
  /// True if the account can sign in with email + password
  /// (Google-only and invite-code accounts have no password).
  static bool get hasPassword =>
      _auth.currentUser?.providerData.any((p) => p.providerId == 'password') ?? false;

  static bool get hasGoogle =>
      _auth.currentUser?.providerData.any((p) => p.providerId == 'google.com') ?? false;

  /// Firebase asks for the current password again before changing it.
  static Future<void> changePassword(String current, String next) async {
    final u = _auth.currentUser!;
    await u.reauthenticateWithCredential(
        EmailAuthProvider.credential(email: u.email!, password: current));
    await u.updatePassword(next);
  }

  /// Doctor edits their own details. The license number is not here on
  /// purpose: the admin verified the doctor with it, so it stays fixed.
  /// The new name also goes on every patient link, so patients see it.
  static Future<void> updateDoctorProfile({
    required String name,
    required String specialty,
    required String workplace,
  }) async {
    final u = _auth.currentUser!;
    final links =
        await _db.collection('links').where('doctorId', isEqualTo: u.uid).get();
    final code = (await userDoc(u.uid).get()).data()?['doctorCode'] as String?;
    final batch = _db.batch()
      ..update(userDoc(u.uid), {
        'name': name.trim(),
        'specialty': specialty.trim(),
        'workplace': workplace.trim(),
      });
    // What patients see when they type this doctor's code
    if (code != null) {
      batch.update(_db.collection('doctorCodes').doc(code), {
        'name': name.trim(),
        'specialty': specialty.trim(),
        'workplace': workplace.trim(),
      });
    }
    for (final l in links.docs) {
      batch.update(l.reference, {'doctorName': name.trim()});
    }
    await batch.commit();
    await u.updateDisplayName(name.trim());
  }

  /// Creates users/{uid} the first time we see this user.
  static Future<void> _ensureUserDoc(User u, {String? name}) async {
    final ref = userDoc(u.uid);
    final snap = await ref.get();
    if (snap.exists) return;
    await ref.set({
      'name': name ?? u.displayName ?? '',
      'email': u.email ?? '',
      'role': null,
      'verified': false,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  /// Turns Firebase error codes into a key from app_strings.dart.
  static String errorKey(Object e) {
    if (e is FirebaseAuthException) {
      switch (e.code) {
        case 'invalid-credential':
        case 'wrong-password':
        case 'user-not-found':
        case 'invalid-email':
          return 'auth_err_invalid';
        case 'email-already-in-use':
        case 'credential-already-in-use':
          return 'auth_err_email_in_use';
        case 'weak-password':
          return 'auth_err_weak';
        case 'network-request-failed':
          return 'auth_err_network';
        case 'too-many-requests':
          return 'auth_err_too_many';
        case 'requires-recent-login':
          return 'auth_err_relogin';
      }
    }
    return 'auth_err_generic';
  }
}
