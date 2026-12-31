import 'package:cloud_firestore/cloud_firestore.dart';

/// Common medicines a patient can pick instead of typing: (Arabic, English).
/// Only names. The app never suggests a medicine or a dose.
const medicineChoices = <(String, String)>[
  // Diabetes, tablets
  ('ميتفورمين (Metformin)', 'Metformin'),
  ('غليميبيريد (Glimepiride)', 'Glimepiride'),
  ('غليكلازيد (Gliclazide)', 'Gliclazide'),
  ('غليبنكلاميد (Glibenclamide)', 'Glibenclamide'),
  ('سيتاغلبتين (Sitagliptin)', 'Sitagliptin'),
  ('فيلداغلبتين (Vildagliptin)', 'Vildagliptin'),
  ('إمباغليفلوزين (Empagliflozin)', 'Empagliflozin'),
  ('داباغليفلوزين (Dapagliflozin)', 'Dapagliflozin'),
  ('بيوغليتازون (Pioglitazone)', 'Pioglitazone'),
  // Diabetes, injections
  ('إنسولين طويل المفعول', 'Long-acting insulin'),
  ('إنسولين سريع المفعول', 'Rapid-acting insulin'),
  ('إنسولين مخلوط', 'Mixed insulin'),
  ('سيماغلوتايد (Semaglutide)', 'Semaglutide'),
  ('ليراغلوتايد (Liraglutide)', 'Liraglutide'),
  // Blood pressure
  ('أملوديبين (Amlodipine)', 'Amlodipine'),
  ('إنالابريل (Enalapril)', 'Enalapril'),
  ('لوسارتان (Losartan)', 'Losartan'),
  ('فالسارتان (Valsartan)', 'Valsartan'),
  // Cholesterol, blood thinner
  ('أتورفاستاتين (Atorvastatin)', 'Atorvastatin'),
  ('روزوفاستاتين (Rosuvastatin)', 'Rosuvastatin'),
  ('أسبرين (Aspirin)', 'Aspirin'),
];

/// How a medicine is counted. Tablets have a strength (mg) printed on the
/// box, insulin is counted in units, anything else is described in words.
enum MedicineForm {
  tablet,
  insulin,
  other;

  /// A first guess from the name; the patient can change it.
  static MedicineForm guess(String name) {
    final n = name.toLowerCase();
    if (n.contains('insulin') || n.contains('نسولين')) return insulin;
    if (n.contains('glutide')) return other; // weekly or daily pens
    return tablet;
  }
}

/// A medicine the patient wrote down, with the times to take it.
class Medicine {
  final String id;
  final String name;
  final String dose; // the patient's own words, e.g. "after food"
  final MedicineForm form;
  final double? strength; // mg in one tablet, null = not known
  final double? amount; // tablets or insulin units each time
  final List<String> times; // "08:00", sorted
  final int? weekday; // null = every day, else DateTime.monday..sunday

  /// When it was added, null until the server has saved it.
  final DateTime? createdAt;

  /// Doses ticked off on [takenDay]. Older days are in doseDays.
  final String takenDay;
  final List<String> _taken;

  const Medicine({
    required this.id,
    required this.name,
    required this.dose,
    required this.times,
    this.form = MedicineForm.other,
    this.strength,
    this.amount,
    this.weekday,
    this.createdAt,
    this.takenDay = '',
    List<String> taken = const [],
  }) : _taken = taken;

  static String dayKey(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  /// mg (tablets) or units (insulin) on a day it's taken, null if a number is
  /// missing. Shown as it is: the app doesn't judge whether it's too much.
  double? get dayTotal {
    final each = amount;
    if (each == null) return null;
    return switch (form) {
      MedicineForm.tablet => strength == null ? null : strength! * each * times.length,
      MedicineForm.insulin => each * times.length,
      MedicineForm.other => null,
    };
  }

  bool get dueToday => weekday == null || weekday == DateTime.now().weekday;

  List<String> get takenToday => takenDay == dayKey(DateTime.now()) ? _taken : const [];

  factory Medicine.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? {};
    return Medicine(
      id: doc.id,
      name: (d['name'] as String?) ?? '',
      dose: (d['dose'] as String?) ?? '',
      form: MedicineForm.values.asNameMap()[d['form']] ?? MedicineForm.other,
      strength: (d['strength'] as num?)?.toDouble(),
      amount: (d['amount'] as num?)?.toDouble(),
      times: [for (final t in (d['times'] as List?) ?? const []) '$t']..sort(),
      weekday: (d['weekday'] as num?)?.toInt(),
      createdAt: (d['createdAt'] as Timestamp?)?.toDate(),
      takenDay: (d['takenDay'] as String?) ?? '',
      taken: [for (final t in (d['taken'] as List?) ?? const []) '$t'],
    );
  }
}
