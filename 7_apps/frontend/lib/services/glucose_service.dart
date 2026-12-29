import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/glucose_reading.dart';

/// Blood sugar readings. The patient adds them; their doctors can read them.
/// Layout: patients/{pid}/glucose/{id} = { value, context, at, note }
class GlucoseService {
  static final _db = FirebaseFirestore.instance;

  static CollectionReference<Map<String, dynamic>> _col(String pid) =>
      _db.collection('patients').doc(pid).collection('glucose');

  /// Saved in the background (works offline, shows up right away).
  static void add(String pid, GlucoseReading r) {
    _col(pid).add(r.toMap()).then((_) {}, onError: (_) {});
  }

  /// Newest first. [days] limits how far back (null = everything).
  static Stream<List<GlucoseReading>> watch(String pid, {int? days}) {
    Query<Map<String, dynamic>> q = _col(pid).orderBy('at', descending: true);
    if (days != null) {
      final from = DateTime.now().subtract(Duration(days: days));
      q = q.where('at', isGreaterThanOrEqualTo: Timestamp.fromDate(from));
    }
    return q.snapshots().map((s) => s.docs.map(GlucoseReading.fromDoc).toList());
  }

  static Future<void> delete(String pid, String id) => _col(pid).doc(id).delete();
}
