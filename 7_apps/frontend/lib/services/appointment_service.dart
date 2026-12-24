import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

/// Appointments a doctor sets for a patient.
/// The patient sees all of theirs; each doctor sees only the ones they set.
///
/// Layout: patients/{pid}/appointments/{id} =
///   { at, type, note, doctorId, doctorName, cancelled, changed, createdAt, updatedAt }
class AppointmentService {
  static final _db = FirebaseFirestore.instance;
  static String get _uid => FirebaseAuth.instance.currentUser!.uid;

  static CollectionReference<Map<String, dynamic>> _items(String pid) =>
      _db.collection('patients').doc(pid).collection('appointments');

  /// Patient's view: every doctor's appointments, soonest first.
  static Stream<List<Appointment>> watch(String pid) => _items(pid)
      .where('at', isGreaterThan: Timestamp.fromDate(DateTime.now().subtract(Appointment.keepFor)))
      .orderBy('at')
      .snapshots()
      .map((snap) => snap.docs.map(Appointment.fromDoc).toList());

  /// Doctor's view: only the ones THIS doctor set (the rules refuse any other
  /// query). Sorted here, so Firestore needs no extra index.
  static Stream<List<Appointment>> watchMine(String pid) => _items(pid)
      .where('doctorId', isEqualTo: _uid)
      .snapshots()
      .map((snap) => snap.docs.map(Appointment.fromDoc).where((a) => a.upcoming).toList()
        ..sort((a, b) => a.at.compareTo(b.at)));

  static Future<void> add(String pid,
          {required DateTime at,
          required AppointmentType type,
          required String note,
          required String doctorName}) =>
      _items(pid).add({
        'at': Timestamp.fromDate(at),
        'type': type.name,
        'note': note,
        'doctorId': _uid,
        'doctorName': doctorName,
        'cancelled': false,
        'changed': false,
        'createdAt': FieldValue.serverTimestamp(),
      });

  /// A new time is marked, so the patient notices it moved.
  static Future<void> edit(String pid, Appointment old,
          {required DateTime at, required AppointmentType type, required String note}) =>
      _items(pid).doc(old.id).update({
        'at': Timestamp.fromDate(at),
        'type': type.name,
        'note': note,
        'changed': old.changed || !at.isAtSameMomentAs(old.at),
        'updatedAt': FieldValue.serverTimestamp(),
      });

  /// Not deleted: the patient must see it was cancelled and not show up.
  static Future<void> cancel(String pid, String id) => _items(pid)
      .doc(id)
      .update({'cancelled': true, 'updatedAt': FieldValue.serverTimestamp()});
}

enum AppointmentType { visit, eye, lab }

class Appointment {
  /// Stays on screen this long after its time, for a patient on the way.
  static const keepFor = Duration(hours: 1);

  final String id;
  final DateTime at;
  final AppointmentType type;
  final String note;
  final String doctorName;
  final bool cancelled;
  final bool changed;

  const Appointment({
    required this.id,
    required this.at,
    required this.type,
    required this.note,
    required this.doctorName,
    required this.cancelled,
    required this.changed,
  });

  bool get upcoming => at.isAfter(DateTime.now().subtract(keepFor));

  /// Two days or less to go.
  bool get soon => at.difference(DateTime.now()) <= const Duration(days: 2);

  /// Calendar days from today: 0 today, 1 tomorrow.
  /// (UTC, so a clock change can't make a day 23 hours long.)
  int get daysLeft {
    final now = DateTime.now();
    return DateTime.utc(at.year, at.month, at.day)
        .difference(DateTime.utc(now.year, now.month, now.day))
        .inDays;
  }

  factory Appointment.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? {};
    return Appointment(
      id: doc.id,
      at: (d['at'] as Timestamp?)?.toDate() ?? DateTime.now(),
      type: AppointmentType.values.asNameMap()[d['type']] ?? AppointmentType.visit,
      note: (d['note'] as String?) ?? '',
      doctorName: (d['doctorName'] as String?) ?? '',
      cancelled: d['cancelled'] == true,
      changed: d['changed'] == true,
    );
  }
}
