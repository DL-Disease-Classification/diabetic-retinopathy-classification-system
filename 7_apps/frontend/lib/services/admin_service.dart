import 'package:cloud_firestore/cloud_firestore.dart';

/// The admin reviews doctors who signed up and approves or rejects them.
///
/// An admin is a normal account whose users/{uid}.role is 'admin'. That role
/// can't be picked in the app: it is set once by hand in the Firebase
/// Console, and the Firestore rules refuse anyone else who tries.
class AdminService {
  static final _users = FirebaseFirestore.instance.collection('users');

  /// Every doctor account, live (newest first).
  static Stream<List<DoctorAccount>> watchDoctors() => _users
      .where('role', isEqualTo: 'doctor')
      .snapshots()
      .map((s) => s.docs.map(DoctorAccount.fromDoc).toList()
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt)));

  static Future<void> approve(String uid) => _users.doc(uid).update({
        'verified': true,
        'rejected': false,
        'rejectReason': FieldValue.delete(),
      });

  static Future<void> reject(String uid, String reason) => _users.doc(uid).update({
        'verified': false,
        'rejected': true,
        'rejectReason': reason.trim(),
      });

  /// Takes back an approval (the doctor goes back to waiting).
  static Future<void> revoke(String uid) => _users.doc(uid).update({'verified': false});
}

enum DoctorStatus { pending, verified, rejected }

class DoctorAccount {
  final String uid;
  final String name;
  final String email;
  final String specialty;
  final String workplace;
  final String licenseNo;
  final bool verified;
  final bool rejected;
  final String rejectReason;
  final DateTime createdAt;

  const DoctorAccount({
    required this.uid,
    required this.name,
    required this.email,
    required this.specialty,
    required this.workplace,
    required this.licenseNo,
    required this.verified,
    required this.rejected,
    required this.rejectReason,
    required this.createdAt,
  });

  DoctorStatus get status => verified
      ? DoctorStatus.verified
      : rejected
          ? DoctorStatus.rejected
          : DoctorStatus.pending;

  factory DoctorAccount.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? {};
    String str(String k) => (d[k] as String?)?.trim() ?? '';
    return DoctorAccount(
      uid: doc.id,
      name: str('name'),
      email: str('email'),
      specialty: str('specialty'),
      workplace: str('workplace'),
      licenseNo: str('licenseNo'),
      verified: d['verified'] == true,
      rejected: d['rejected'] == true,
      rejectReason: str('rejectReason'),
      createdAt: (d['createdAt'] as Timestamp?)?.toDate() ?? DateTime(2000),
    );
  }
}
