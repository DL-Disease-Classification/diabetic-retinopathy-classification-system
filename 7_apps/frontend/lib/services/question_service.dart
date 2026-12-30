import 'package:cloud_firestore/cloud_firestore.dart';

/// Questions the patient writes down to ask at the next visit. A private list:
/// doctors can't see it, so nobody waits here for an answer.
///
/// Layout: patients/{pid}/questions/{id} = { text, done, createdAt }
class QuestionService {
  static final _db = FirebaseFirestore.instance;

  /// Same limit as in the Firestore rules.
  static const maxLength = 300;

  static CollectionReference<Map<String, dynamic>> _col(String pid) =>
      _db.collection('patients').doc(pid).collection('questions');

  /// Still to ask first (in the order they were written), asked ones last.
  static Stream<List<Question>> watch(String pid) =>
      _col(pid).snapshots().map((snap) => snap.docs.map(Question.fromDoc).toList()
        ..sort((a, b) => a.done != b.done
            ? (a.done ? 1 : -1)
            : a.createdAt.compareTo(b.createdAt)));

  static Future<void> add(String pid, String text) async {
    await _col(pid).add(
        {'text': text.trim(), 'done': false, 'createdAt': FieldValue.serverTimestamp()});
  }

  static Future<void> setDone(String pid, String id, bool done) =>
      _col(pid).doc(id).update({'done': done});

  static Future<void> delete(String pid, String id) => _col(pid).doc(id).delete();
}

class Question {
  final String id;
  final String text;
  final bool done; // already asked
  final DateTime createdAt;
  const Question(
      {required this.id, required this.text, required this.done, required this.createdAt});

  factory Question.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? {};
    return Question(
      id: doc.id,
      text: (d['text'] as String?) ?? '',
      done: d['done'] == true,
      createdAt: (d['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }
}
