import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

/// Links doctors and patients. Two ways:
///
/// 1) The patient already has the app:
///    every patient has a code (P-XXXXXX) on their Profile page.
///    The doctor types it -> the patient joins the doctor's list.
///
/// 2) The patient has no account yet:
///    the doctor creates a profile (name + phone) and gets an invite code
///    (I-XXXXXX). The doctor can add scans to it right away. Later the
///    patient enters the invite code + their phone number (from the Welcome
///    screen, no email needed, or from their Profile page) and the profile's
///    scans and messages move into their own account.
///
/// Firestore layout:
///   patients/{pid}                 pid = uid for patients with an account,
///                                  random id for doctor-made profiles
///     { name, phone, phoneKey, ownerUid (null = no account yet), createdBy, inviteCode }
///   patients/{pid}/scans/{scanId}
///   patients/{pid}/messages/{messageId}   (see message_service.dart)
///   patients/{pid}/teamNotes/{noteId}     (see team_note_service.dart)
///   patientCodes/{P-XXXXXX} = { pid, name }
///   invites/{I-XXXXXX}      = { pid, doctorId, doctorName }
///   links/{doctorUid}_{pid} = { doctorId, patientId, patientName, doctorName,
///                               hasAccount, inviteCode, code, createdAt,
///                               paused, shareGlucose, shareAllScans }  <- patient's privacy choices
///   doctorCodes/{D-XXXXXX}  = { doctorId, name, specialty, workplace }
///   linkRequests/{doctorUid}_{pid} = { doctorId, patientId, patientName, doctorName, code, createdAt }
///
/// 3) The patient asks to join a doctor's list: they type the doctor's code
///    (D-XXXXXX), a request goes to the doctor, and the link is made only
///    when the doctor accepts.
class LinkService {
  static final _db = FirebaseFirestore.instance;
  static String get _uid => FirebaseAuth.instance.currentUser!.uid;

  static CollectionReference<Map<String, dynamic>> get _links => _db.collection('links');

  // ---------- Codes ----------

  // No 0/O or 1/I/L, so codes are easy to read out loud.
  static const _alphabet = 'ABCDEFGHJKMNPQRSTUVWXYZ23456789';

  static String _newCode(String prefix) {
    final r = Random.secure();
    final body = List.generate(6, (_) => _alphabet[r.nextInt(_alphabet.length)]).join();
    return '$prefix-$body';
  }

  /// "p-k7m 3qx" / "K7M3QX" -> "P-K7M3QX"
  static String normalize(String raw, String prefix) {
    var c = raw.toUpperCase().replaceAll(RegExp(r'[^A-Z0-9]'), '');
    if (c.startsWith(prefix) && c.length == 7) c = c.substring(1);
    return '$prefix-$c';
  }

  /// "0599 123 456", "+970599123456", "٠٥٩٩١٢٣٤٥٦" -> "599123456"
  /// (digits only, Arabic digits converted, last 9 digits) so the same number
  /// always compares equal however it was typed.
  static String phoneKey(String raw) {
    final d = _digits(raw);
    return d.length > 9 ? d.substring(d.length - 9) : d;
  }

  static String _digits(String raw) {
    const arabic = '٠١٢٣٤٥٦٧٨٩';
    const persian = '۰۱۲۳۴۵۶۷۸۹';
    final b = StringBuffer();
    for (final ch in raw.split('')) {
      final a = arabic.indexOf(ch), p = persian.indexOf(ch);
      if (a >= 0) {
        b.write(a);
      } else if (p >= 0) {
        b.write(p);
      } else if (RegExp(r'[0-9]').hasMatch(ch)) {
        b.write(ch);
      }
    }
    return b.toString();
  }

  /// The country code if it was typed with the number ('+970...', '00970...'),
  /// or null for a local number ('059...').
  static String? countryCode(String raw) {
    final d = _digits(raw).replaceFirst(RegExp('^00'), '');
    if (d.length <= 10) return null;
    if (d.startsWith('970') || d.startsWith('972')) return d.substring(0, 3);
    return d.substring(0, d.length - 9);
  }

  static bool isValidPhone(String raw) => phoneKey(raw).length == 9;

  // ---------- Patient side ----------

  /// Returns this patient's code, creating it (and their patients/{uid}
  /// profile) the first time.
  static Future<String> ensurePatientCode(String name) async {
    final userRef = _db.collection('users').doc(_uid);
    final existing = (await userRef.get()).data()?['patientCode'] as String?;

    await _db.collection('patients').doc(_uid).set(
      {'name': name, 'ownerUid': _uid, 'createdBy': _uid},
      SetOptions(merge: true),
    );
    if (existing != null) return existing;

    // The rules only allow *creating* a code, so if a code is already taken
    // the write is refused and we simply try another one.
    for (var i = 0; i < 5; i++) {
      final code = _newCode('P');
      try {
        await _db.collection('patientCodes').doc(code).set({'pid': _uid, 'name': name});
        await userRef.update({'patientCode': code});
        return code;
      } on FirebaseException catch (e) {
        if (e.code != 'permission-denied') rethrow;
      }
    }
    throw const LinkException('auth_err_generic');
  }

  /// Patient enters the invite code their doctor gave them + their phone number.
  /// The code says which profile; the phone number proves it's theirs
  /// (the Firestore rules compare it with the number the doctor entered).
  /// Moves the doctor-made profile's scans and messages into the patient's account.
  ///
  /// [newAccount] = true when they came straight from the Welcome screen with
  /// no account (anonymous sign-in): their name and role come from the profile.
  static Future<ClaimResult> claimInvite(
    String rawCode,
    String rawPhone, {
    bool newAccount = false,
    String myName = '',
  }) async {
    final code = normalize(rawCode, 'I');
    final invite = await _db.collection('invites').doc(code).get();
    if (!invite.exists) throw const LinkException('link_err_code');

    final oldPid = invite['pid'] as String;
    final doctorId = invite['doctorId'] as String;
    final doctorName = (invite.data()?['doctorName'] as String?) ?? '';
    final oldProfile = _db.collection('patients').doc(oldPid);

    // 1) Take ownership. The rules refuse it unless the phone number matches.
    try {
      await oldProfile.update({
        'ownerUid': _uid,
        'claimCode': code,
        'claimPhone': phoneKey(rawPhone),
      });
    } on FirebaseException catch (e) {
      if (e.code == 'permission-denied') throw const LinkException('link_err_phone');
      rethrow;
    }

    // Now it's ours, so we can read the name the doctor typed.
    final profileName = ((await oldProfile.get()).data()?['name'] as String?) ?? '';
    final name = newAccount ? profileName : myName;

    if (newAccount) {
      await _db.collection('users').doc(_uid).update({
        'role': 'patient',
        'verified': true,
        'name': profileName,
      });
    }

    // 2) Copy its scans, messages and team notes into my profile, link the doctor to me, clean up.
    final me = _db.collection('patients').doc(_uid);
    final batch = _db.batch();
    for (final sub in ['scans', 'messages', 'teamNotes', 'privateNotes', 'appointments']) {
      final docs = await oldProfile.collection(sub).get();
      for (final d in docs.docs) {
        batch.set(me.collection(sub).doc(d.id), d.data());
        batch.delete(d.reference);
      }
    }
    batch.set(_links.doc('${doctorId}_$_uid'), {
      'doctorId': doctorId,
      'patientId': _uid,
      'patientName': name,
      'doctorName': doctorName,
      'hasAccount': true,
      'code': code,
      'createdAt': FieldValue.serverTimestamp(),
    });
    batch.delete(_links.doc('${doctorId}_$oldPid'));
    batch.delete(_db.collection('invites').doc(code));
    await batch.commit();

    await oldProfile.delete();

    // Give them their own patient code too (needs the name, so done last).
    try {
      await ensurePatientCode(name);
    } catch (_) {}

    return ClaimResult(name: name, doctorName: doctorName);
  }

  /// The patient's current code, live from their user document, so the
  /// screen changes the moment the code changes.
  static Stream<String?> watchMyCode() => _db
      .collection('users')
      .doc(_uid)
      .snapshots()
      .map((d) => d.data()?['patientCode'] as String?);

  /// Live list of the patient's doctors.
  static Stream<List<DoctorLink>> myDoctors() => _links
      .where('patientId', isEqualTo: _uid)
      .snapshots()
      .map((snap) => snap.docs.map(DoctorLink.fromDoc).toList()
        ..sort((a, b) => a.createdAt.compareTo(b.createdAt)));

  /// Patient's privacy choices for one doctor. Only the fields given change.
  /// The Firestore rules enforce them, so a doctor can't get around them.
  ///  - [paused]: the doctor stays on the list but sees nothing in the file
  ///  - [shareGlucose]: the doctor can see the blood sugar log
  ///  - [shareAllScans]: the doctor sees other doctors' scans too (off = only their own)
  static Future<void> setSharing(String doctorId,
      {bool? paused, bool? shareGlucose, bool? shareAllScans}) {
    return _links.doc('${doctorId}_$_uid').update({
      if (paused != null) 'paused': paused,
      if (shareGlucose != null) 'shareGlucose': shareGlucose,
      if (shareAllScans != null) 'shareAllScans': shareAllScans,
    });
  }

  // ---------- Requests: patient asks, doctor accepts ----------

  /// Finds a doctor by their code (D-XXXXXX).
  static Future<DoctorInfo> lookupDoctor(String raw) async {
    final code = normalize(raw, 'D');
    final snap = await _db.collection('doctorCodes').doc(code).get();
    if (!snap.exists) throw const LinkException('link_err_code');
    final d = snap.data()!;
    return DoctorInfo(
      code: code,
      doctorId: d['doctorId'] as String,
      name: (d['name'] as String?) ?? '',
      specialty: (d['specialty'] as String?) ?? '',
      workplace: (d['workplace'] as String?) ?? '',
    );
  }

  /// Patient sends a request to join this doctor's list.
  static Future<void> requestDoctor(DoctorInfo doctor, {required String myName}) async {
    final id = '${doctor.doctorId}_$_uid';
    if ((await _links.doc(id).get()).exists) throw const LinkException('link_err_already_doctor');
    final req = _db.collection('linkRequests').doc(id);
    if ((await req.get()).exists) throw const LinkException('request_err_already');
    await req.set({
      'doctorId': doctor.doctorId,
      'patientId': _uid,
      'patientName': myName,
      'doctorName': doctor.name,
      'code': doctor.code,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  /// The patient's requests still waiting for the doctor.
  static Stream<List<LinkRequest>> myRequests() => _db
      .collection('linkRequests')
      .where('patientId', isEqualTo: _uid)
      .snapshots()
      .map((s) => s.docs.map(LinkRequest.fromDoc).toList());

  /// Patient withdraws a request, or the doctor turns it down.
  static Future<void> deleteRequest(LinkRequest r) =>
      _db.collection('linkRequests').doc('${r.doctorId}_${r.patientId}').delete();

  /// Patient changes their name. Updated everywhere it's shown, including
  /// every doctor's patient list.
  static Future<void> renamePatient(String newName) async {
    final name = newName.trim();
    final userRef = _db.collection('users').doc(_uid);
    final code = (await userRef.get()).data()?['patientCode'] as String?;
    final links = await _links.where('patientId', isEqualTo: _uid).get();

    final batch = _db.batch()
      ..update(userRef, {'name': name})
      ..set(_db.collection('patients').doc(_uid),
          {'name': name, 'ownerUid': _uid, 'createdBy': _uid}, SetOptions(merge: true));
    if (code != null) batch.update(_db.collection('patientCodes').doc(code), {'name': name});
    for (final l in links.docs) {
      batch.update(l.reference, {'patientName': name});
    }
    await batch.commit();
    await FirebaseAuth.instance.currentUser?.updateDisplayName(name);
  }

  /// New patient code; the old one stops working. Doctors already linked
  /// stay linked.
  static Future<String> newPatientCode(String name) async {
    final userRef = _db.collection('users').doc(_uid);
    final old = (await userRef.get()).data()?['patientCode'] as String?;
    // 1) Reserve a new code. Only this step retries: "permission-denied"
    //    here means the code is already taken by someone else.
    String? code;
    for (var i = 0; i < 5 && code == null; i++) {
      final candidate = _newCode('P');
      try {
        await _db.collection('patientCodes').doc(candidate).set({'pid': _uid, 'name': name});
        code = candidate;
      } on FirebaseException catch (e) {
        if (e.code != 'permission-denied') rethrow;
      }
    }
    if (code == null) throw const LinkException('auth_err_generic');

    // 2) Switch to it, then 3) retire the old one so it stops working.
    await userRef.update({'patientCode': code});
    if (old != null && old != code) {
      await _db.collection('patientCodes').doc(old).delete();
    }
    return code;
  }

  // ---------- Doctor side ----------

  /// Live list of this doctor's patients (newest first).
  /// [myName] fills in the doctor's name on links made before it was stored,
  /// so patients see who their doctor is.
  static Stream<List<PatientLink>> myPatients({String myName = ''}) => _links
      .where('doctorId', isEqualTo: _uid)
      .snapshots()
      .map((snap) {
        if (myName.isNotEmpty) {
          for (final d in snap.docs) {
            if ((d.data()['doctorName'] as String?)?.isNotEmpty != true) {
              d.reference.update({'doctorName': myName}).catchError((_) {});
            }
          }
        }
        return snap.docs.map(PatientLink.fromDoc).toList()
          ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
      });

  /// This doctor's link to the patient, live: null once it's gone. Also
  /// carries the patient's privacy choices, so the page updates the moment
  /// the patient changes them.
  static Stream<PatientLink?> watchLink(String pid) => _links
      .doc('${_uid}_$pid')
      .snapshots()
      .map((d) => d.exists ? PatientLink.fromDoc(d) : null);

  /// Requests from patients waiting for this doctor (oldest first).
  static Stream<List<LinkRequest>> incomingRequests() => _db
      .collection('linkRequests')
      .where('doctorId', isEqualTo: _uid)
      .snapshots()
      .map((s) => s.docs.map(LinkRequest.fromDoc).toList()
        ..sort((a, b) => a.createdAt.compareTo(b.createdAt)));

  /// Doctor accepts: the link is made and the request removed, together.
  static Future<void> acceptRequest(LinkRequest r, {required String doctorName}) async {
    final id = '${_uid}_${r.patientId}';
    await (_db.batch()
          ..set(_links.doc(id), {
            'doctorId': _uid,
            'patientId': r.patientId,
            'patientName': r.patientName,
            'doctorName': doctorName,
            'hasAccount': true,
            'code': '',
            'viaRequest': true,
            'createdAt': FieldValue.serverTimestamp(),
          })
          ..delete(_db.collection('linkRequests').doc(id)))
        .commit();
  }

  /// The doctor's own code (D-XXXXXX) that patients use to send requests.
  /// Made the first time it's needed; kept on the doctor's user document.
  static Future<String> ensureDoctorCode() async {
    final userRef = _db.collection('users').doc(_uid);
    final user = (await userRef.get()).data() ?? {};
    final existing = user['doctorCode'] as String?;
    if (existing != null) return existing;
    for (var i = 0; i < 5; i++) {
      final code = _newCode('D');
      try {
        await _db.collection('doctorCodes').doc(code).set({
          'doctorId': _uid,
          'name': user['name'] ?? '',
          'specialty': user['specialty'] ?? '',
          'workplace': user['workplace'] ?? '',
        });
        await userRef.update({'doctorCode': code});
        return code;
      } on FirebaseException catch (e) {
        if (e.code != 'permission-denied') rethrow; // taken -> try another
      }
    }
    throw const LinkException('auth_err_generic');
  }

  /// Doctor removes a patient from their list.
  /// - Patient with an account: only the link goes. Their file stays theirs.
  /// - Doctor-made file nobody has claimed: the whole file is deleted
  ///   (scans, messages, notes, invite code), since it belongs to no one else.
  static Future<void> removePatient(PatientLink link) async {
    final pid = link.patientId;
    final linkRef = _links.doc('${_uid}_$pid');
    if (!link.hasAccount) {
      final profile = _db.collection('patients').doc(pid);
      final batch = _db.batch();
      // Messages, appointments and private notes can only be read by the doctor who wrote
      // them, so the query must ask for this doctor's only, or it's refused.
      // (Nobody else can write in a file that has no owner yet.)
      final parts = <Query<Map<String, dynamic>>>[
        profile.collection('scans'),
        profile.collection('teamNotes'),
        profile.collection('messages').where('doctorId', isEqualTo: _uid),
        profile.collection('appointments').where('doctorId', isEqualTo: _uid),
        profile.collection('privateNotes').where('doctorId', isEqualTo: _uid),
      ];
      for (final part in parts) {
        for (final d in (await part.get()).docs) {
          batch.delete(d.reference);
        }
      }
      if (link.inviteCode != null) batch.delete(_db.collection('invites').doc(link.inviteCode));
      batch.delete(profile);
      await batch.commit();
    }
    await linkRef.delete(); // last: the rules above need the link to still exist
  }

  /// Way 1: the patient has the app and gave us their code.
  /// Returns the patient's name.
  static Future<String> addByCode(String raw, {required String doctorName}) async {
    final code = normalize(raw, 'P');
    final snap = await _db.collection('patientCodes').doc(code).get();
    if (!snap.exists) throw const LinkException('link_err_code');

    final pid = snap['pid'] as String;
    final name = (snap['name'] as String?) ?? '';
    final linkRef = _links.doc('${_uid}_$pid');
    if ((await linkRef.get()).exists) throw const LinkException('link_err_already');

    await linkRef.set({
      'doctorId': _uid,
      'patientId': pid,
      'patientName': name,
      'doctorName': doctorName,
      'hasAccount': true,
      'code': code,
      'createdAt': FieldValue.serverTimestamp(),
    });
    return name;
  }

  /// Way 2: the patient has no account. Returns the invite code to give them.
  /// [phone] is required: the patient must type the same number to claim it.
  /// The phone number of a patient this doctor made a file for.
  static Future<String> patientPhone(String pid) async =>
      ((await _db.collection('patients').doc(pid).get()).data()?['phone'] as String?) ?? '';

  static Future<String> createProfile({
    required String name,
    required String phone,
    required String doctorName,
  }) async {
    for (var i = 0; i < 5; i++) {
      final code = _newCode('I');
      final profile = _db.collection('patients').doc();
      final batch = _db.batch()
        ..set(profile, {
          'name': name.trim(),
          'phone': phone.trim(),
          'phoneKey': phoneKey(phone), // compared by the rules when claiming
          'ownerUid': null,
          'createdBy': _uid,
          'inviteCode': code,
          'createdAt': FieldValue.serverTimestamp(),
        })
        ..set(_db.collection('invites').doc(code), {
          'pid': profile.id,
          'doctorId': _uid,
          'doctorName': doctorName,
        })
        ..set(_links.doc('${_uid}_${profile.id}'), {
          'doctorId': _uid,
          'patientId': profile.id,
          'patientName': name.trim(),
          'doctorName': doctorName,
          'hasAccount': false,
          'inviteCode': code,
          'code': '',
          'createdAt': FieldValue.serverTimestamp(),
        });
      try {
        await batch.commit();
        return code;
      } on FirebaseException catch (e) {
        // Invite code already taken -> try another one.
        if (e.code != 'permission-denied') rethrow;
      }
    }
    throw const LinkException('auth_err_generic');
  }
}

/// One row in the doctor's patient list.
class PatientLink {
  final String patientId;
  final String name;
  final bool hasAccount;
  final String? inviteCode;
  final DateTime createdAt;
  // The patient's privacy choices for this doctor
  final bool paused;
  final bool shareGlucose;
  final bool shareAllScans;

  const PatientLink({
    required this.patientId,
    required this.name,
    required this.hasAccount,
    this.inviteCode,
    required this.createdAt,
    this.paused = false,
    this.shareGlucose = true,
    this.shareAllScans = true,
  });

  factory PatientLink.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? {};
    return PatientLink(
      patientId: d['patientId'] as String,
      name: (d['patientName'] as String?) ?? '',
      hasAccount: d['hasAccount'] != false,
      inviteCode: d['inviteCode'] as String?,
      createdAt: (d['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      paused: d['paused'] == true,
      shareGlucose: d['shareGlucose'] != false,
      shareAllScans: d['shareAllScans'] != false,
    );
  }
}

/// One of the patient's doctors (patient's view).
class DoctorLink {
  final String doctorId;
  final String doctorName;
  final DateTime createdAt;
  final bool paused;
  final bool shareGlucose;
  final bool shareAllScans;
  const DoctorLink({
    required this.doctorId,
    required this.doctorName,
    required this.createdAt,
    this.paused = false,
    this.shareGlucose = true,
    this.shareAllScans = true,
  });

  factory DoctorLink.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? {};
    return DoctorLink(
      doctorId: d['doctorId'] as String,
      doctorName: (d['doctorName'] as String?) ?? '',
      createdAt: (d['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      paused: d['paused'] == true,
      shareGlucose: d['shareGlucose'] != false,
      shareAllScans: d['shareAllScans'] != false,
    );
  }
}

/// A doctor found by their code (patient's side, before sending a request).
class DoctorInfo {
  final String code;
  final String doctorId;
  final String name;
  final String specialty;
  final String workplace;
  const DoctorInfo({
    required this.code,
    required this.doctorId,
    required this.name,
    required this.specialty,
    required this.workplace,
  });
}

/// A patient's request to join a doctor's list.
class LinkRequest {
  final String doctorId;
  final String patientId;
  final String patientName;
  final String doctorName;
  final DateTime createdAt;
  const LinkRequest({
    required this.doctorId,
    required this.patientId,
    required this.patientName,
    required this.doctorName,
    required this.createdAt,
  });

  factory LinkRequest.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? {};
    return LinkRequest(
      doctorId: d['doctorId'] as String,
      patientId: d['patientId'] as String,
      patientName: (d['patientName'] as String?) ?? '',
      doctorName: (d['doctorName'] as String?) ?? '',
      createdAt: (d['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }
}

class ClaimResult {
  final String name;
  final String doctorName;
  const ClaimResult({required this.name, required this.doctorName});
}

/// Error with a key from app_strings.dart.
class LinkException implements Exception {
  final String key;
  const LinkException(this.key);
}
