import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/health_reading.dart';
import '../models/medicine.dart';

/// HbA1c, blood pressure and medicines, all written by the patient. Doctors need
/// the health log to be shared (shareGlucose) to read the measurements. The
/// medicines are open to every doctor the patient shares their file with.
///
/// Layout:
///   patients/{pid}/measurements/{id} = { kind, value, value2, at }
///   patients/{pid}/medicines/{id}    = { name, dose, form, strength, amount, times, weekday,
///                                        takenDay, taken, createdAt }
class HealthService {
  static final _db = FirebaseFirestore.instance;

  static CollectionReference<Map<String, dynamic>> _col(String pid, String name) =>
      _db.collection('patients').doc(pid).collection(name);

  // ----- HbA1c and blood pressure -----

  /// Both kinds together, newest first. Screens pick the kind they show, so
  /// Firestore needs no extra index.
  static Stream<List<HealthReading>> watch(String pid) => _col(pid, 'measurements')
      .orderBy('at', descending: true)
      .limit(300)
      .snapshots()
      .map((s) => s.docs.map(HealthReading.fromDoc).toList());

  static Future<void> add(String pid, HealthReading r) async {
    await _col(pid, 'measurements').add(r.toMap());
  }

  static Future<void> delete(String pid, String id) =>
      _col(pid, 'measurements').doc(id).delete();

  // ----- Medicines -----

  static Stream<List<Medicine>> watchMedicines(String pid) => _col(pid, 'medicines')
      .snapshots()
      .map((s) => s.docs.map(Medicine.fromDoc).toList()
        ..sort((a, b) => a.name.compareTo(b.name)));

  /// Adds the medicine, or changes it when it has an id.
  static Future<void> saveMedicine(String pid, Medicine m) async {
    final data = {
      'name': m.name,
      'dose': m.dose,
      'form': m.form.name,
      'strength': m.strength,
      'amount': m.amount,
      'times': m.times,
      'weekday': m.weekday,
    };
    if (m.id.isEmpty) {
      await _col(pid, 'medicines').add({...data, 'createdAt': FieldValue.serverTimestamp()});
    } else {
      await _col(pid, 'medicines').doc(m.id).update(data);
    }
  }

  static Future<void> deleteMedicine(String pid, String id) =>
      _col(pid, 'medicines').doc(id).delete();

  /// Ticks one of today's doses, or unticks it.
  static Future<void> setTaken(String pid, Medicine m, String time, bool taken) =>
      _col(pid, 'medicines').doc(m.id).update({
        'takenDay': Medicine.dayKey(DateTime.now()),
        'taken': [
          for (final t in m.takenToday) if (t != time) t,
          if (taken) time,
        ],
      });
}
