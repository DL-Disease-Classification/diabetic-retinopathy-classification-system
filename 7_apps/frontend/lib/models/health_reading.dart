import 'package:cloud_firestore/cloud_firestore.dart';

import 'glucose_reading.dart' show GlucoseStatus;

/// HbA1c comes from a lab test, blood pressure from a home device.
enum HealthKind { a1c, pressure }

/// ⚠️ ALL HbA1c and blood pressure limits live here.
/// General targets for adults with diabetes, used as a starting point. They
/// must be reviewed by the supervisor / medical advisor: targets differ per patient.
class HealthLimits {
  static const double a1cGoal = 7.0; // %, at or above this = high
  static const double a1cVeryHigh = 9.0;

  static const int sysGoal = 130, diaGoal = 80; // mmHg, at or above = high
  static const int sysUrgent = 180, diaUrgent = 120; // above = urgent warning
  static const int sysLow = 90, diaLow = 60; // below = low

  // Values the app accepts at all (typos are refused)
  static const double a1cMin = 3.5, a1cMax = 20;
  static const int sysMin = 60, sysMax = 260, diaMin = 30, diaMax = 160;

  /// Average blood sugar (mg/dL) that goes with an HbA1c result
  /// (ADAG study formula, the one labs use).
  static int averageFor(double a1c) => (28.7 * a1c - 46.7).round();
}

class HealthReading {
  final String id;
  final HealthKind kind;
  final double value; // HbA1c %, or the upper pressure number
  final double? value2; // the lower pressure number
  final DateTime at;

  const HealthReading(
      {required this.id, required this.kind, required this.value, this.value2, required this.at});

  GlucoseStatus get status {
    if (kind == HealthKind.a1c) {
      if (value >= HealthLimits.a1cVeryHigh) return GlucoseStatus.veryHigh;
      return value >= HealthLimits.a1cGoal ? GlucoseStatus.high : GlucoseStatus.normal;
    }
    final dia = value2 ?? 0;
    if (value > HealthLimits.sysUrgent || dia > HealthLimits.diaUrgent) {
      return GlucoseStatus.veryHigh;
    }
    if (value >= HealthLimits.sysGoal || dia >= HealthLimits.diaGoal) return GlucoseStatus.high;
    if (value < HealthLimits.sysLow || dia < HealthLimits.diaLow) return GlucoseStatus.low;
    return GlucoseStatus.normal;
  }

  /// "7.2%" or "130/80"
  String get text => kind == HealthKind.a1c
      ? '${value.toStringAsFixed(1)}%'
      : '${value.round()}/${(value2 ?? 0).round()}';

  Map<String, dynamic> toMap() => {
        'kind': kind.name,
        'value': value,
        if (value2 != null) 'value2': value2,
        'at': Timestamp.fromDate(at),
      };

  factory HealthReading.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? {};
    return HealthReading(
      id: doc.id,
      kind: HealthKind.values.asNameMap()[d['kind']] ?? HealthKind.pressure,
      value: ((d['value'] as num?) ?? 0).toDouble(),
      value2: (d['value2'] as num?)?.toDouble(),
      at: (d['at'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }
}
