import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

/// A doctor's own notes on a patient: only the doctor who wrote a note can
/// see it (not the patient, not the patient's other doctors). Handy as a
/// reminder when they come back to the file.
///
/// A note is either about the whole file (scanId null) or about one scan.
/// Any linked doctor can write one on any scan, including another doctor's.
///
/// Layout: patients/{pid}/privateNotes/{id} =
///   { text, doctorId, scanId (or null), createdAt, updatedAt }
class PrivateNoteService {
  static final _db = FirebaseFirestore.instance;
  static String get _uid => FirebaseAuth.instance.currentUser!.uid;

  static CollectionReference<Map<String, dynamic>> _notes(String pid) =>
      _db.collection('patients').doc(pid).collection('privateNotes');

  /// My notes on this patient, newest first. [scanId] null = notes about the
  /// whole file. We ask only for this doctor's notes (the rules refuse any
  /// other query) and pick the scan here, so no extra index is needed.
  static Stream<List<PrivateNote>> watch(String pid, {String? scanId}) => _notes(pid)
      .where('doctorId', isEqualTo: _uid)
      .snapshots()
      .map((snap) => snap.docs
          .map(PrivateNote.fromDoc)
          .where((n) => n.scanId == scanId)
          .toList()
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt)));

  static Future<void> add(String pid, String text, {String? scanId}) => _notes(pid).add({
        'text': text.trim(),
        'doctorId': _uid,
        'scanId': scanId,
        'createdAt': FieldValue.serverTimestamp(),
      });

  static Future<void> edit(String pid, String id, String text) =>
      _notes(pid).doc(id).update({'text': text.trim(), 'updatedAt': FieldValue.serverTimestamp()});

  static Future<void> delete(String pid, String id) => _notes(pid).doc(id).delete();
}

class PrivateNote {
  final String id;
  final String text;
  final String? scanId;
  final DateTime createdAt;
  final bool edited;

  const PrivateNote({
    required this.id,
    required this.text,
    required this.scanId,
    required this.createdAt,
    required this.edited,
  });

  factory PrivateNote.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? {};
    return PrivateNote(
      id: doc.id,
      text: (d['text'] as String?) ?? '',
      scanId: d['scanId'] as String?,
      createdAt: (d['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      edited: d['updatedAt'] != null,
    );
  }
}
