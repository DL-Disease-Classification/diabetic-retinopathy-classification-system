import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

/// Notes about a patient shared by ALL of the patient's doctors
/// (allergies, medicines, past surgery...). The patient does not see them.
///
/// Layout: patients/{pid}/teamNotes/{id} =
///   { text, important, doctorId, doctorName, createdAt }
class TeamNoteService {
  static final _db = FirebaseFirestore.instance;

  static CollectionReference<Map<String, dynamic>> _notes(String pid) =>
      _db.collection('patients').doc(pid).collection('teamNotes');

  static Future<void> add(String pid, String text,
          {required bool important, required String doctorName}) =>
      _notes(pid).add({
        'text': text.trim(),
        'important': important,
        'doctorId': FirebaseAuth.instance.currentUser!.uid,
        'doctorName': doctorName,
        'createdAt': FieldValue.serverTimestamp(),
      });

  /// Important notes first, then newest first.
  static Stream<List<TeamNote>> watch(String pid) =>
      _notes(pid).snapshots().map((snap) => snap.docs.map(TeamNote.fromDoc).toList()
        ..sort((a, b) {
          if (a.important != b.important) return a.important ? -1 : 1;
          return b.createdAt.compareTo(a.createdAt);
        }));

  static Future<void> delete(String pid, String id) => _notes(pid).doc(id).delete();
}

class TeamNote {
  final String id;
  final String text;
  final bool important;
  final String doctorId;
  final String doctorName;
  final DateTime createdAt;

  const TeamNote({
    required this.id,
    required this.text,
    required this.important,
    required this.doctorId,
    required this.doctorName,
    required this.createdAt,
  });

  factory TeamNote.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? {};
    return TeamNote(
      id: doc.id,
      text: (d['text'] as String?) ?? '',
      important: d['important'] == true,
      doctorId: (d['doctorId'] as String?) ?? '',
      doctorName: (d['doctorName'] as String?) ?? '',
      createdAt: (d['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }
}
