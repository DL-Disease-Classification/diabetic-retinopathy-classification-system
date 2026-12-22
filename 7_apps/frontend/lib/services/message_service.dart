import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

/// One-way messages from a doctor to a patient (the patient reads, doesn't reply).
/// Private: each doctor sees only their own messages; the patient sees all.
///
/// Layout: patients/{pid}/messages/{id} =
///   { text, doctorId, doctorName, createdAt, read,
///     deleted, deletedAt }  <- only on a message the doctor took back
class MessageService {
  static final _db = FirebaseFirestore.instance;

  static CollectionReference<Map<String, dynamic>> _messages(String pid) =>
      _db.collection('patients').doc(pid).collection('messages');

  /// Doctor sends a message. Like scans, it shows up right away and
  /// uploads in the background.
  static Future<void> send(String pid, String text, {required String doctorName}) =>
      _messages(pid).add({
        'text': text.trim(),
        'doctorId': FirebaseAuth.instance.currentUser!.uid,
        'doctorName': doctorName,
        'createdAt': FieldValue.serverTimestamp(),
        'read': false,
      });

  /// Live list, newest first.
  static Stream<List<DoctorMessage>> watch(String pid) => _messages(pid)
      .orderBy('createdAt', descending: true)
      .snapshots()
      .map((snap) => snap.docs.map(DoctorMessage.fromDoc).toList());

  /// Doctor's view: only the messages THIS doctor sent to the patient.
  /// (Messages are private between one doctor and the patient. Sorted here
  /// instead of in the query, so Firestore needs no extra index.)
  static Stream<List<DoctorMessage>> watchMine(String pid) => _messages(pid)
      .where('doctorId', isEqualTo: FirebaseAuth.instance.currentUser!.uid)
      .snapshots()
      .map((snap) => snap.docs.map(DoctorMessage.fromDoc).toList()
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt)));

  /// Patient opened the messages screen.
  static Future<void> markAllRead(String pid, List<DoctorMessage> list) async {
    final unread = list.where((m) => !m.read).toList();
    if (unread.isEmpty) return;
    final batch = _db.batch();
    for (final m in unread) {
      batch.update(_messages(pid).doc(m.id), {'read': true});
    }
    await batch.commit();
  }

  /// Doctor takes a message back. Its text is wiped for good, but the message
  /// stays in the conversation marked as deleted, so the patient knows.
  static Future<void> delete(String pid, String id) => _messages(pid).doc(id).update({
        'text': '',
        'deleted': true,
        'deletedAt': FieldValue.serverTimestamp(),
      });
}

class DoctorMessage {
  final String id;
  final String text;
  final String doctorId;
  final String doctorName;
  final DateTime createdAt;
  final bool read;
  final bool deleted;

  const DoctorMessage({
    required this.id,
    required this.text,
    required this.doctorId,
    required this.doctorName,
    required this.createdAt,
    required this.read,
    this.deleted = false,
  });

  /// Still needs the patient's attention (a deleted message doesn't).
  bool get unread => !read && !deleted;

  factory DoctorMessage.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? {};
    return DoctorMessage(
      id: doc.id,
      text: (d['text'] as String?) ?? '',
      doctorId: (d['doctorId'] as String?) ?? '',
      doctorName: (d['doctorName'] as String?) ?? '',
      // null for a moment while a just-sent message waits for the server time
      createdAt: (d['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      read: d['read'] == true,
      deleted: d['deleted'] == true,
    );
  }
}
