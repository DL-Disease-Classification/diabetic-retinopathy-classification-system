import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

/// When the reading was taken. Normal ranges differ for each.
enum GlucoseContext { fasting, beforeMeal, afterMeal, bedtime, random }

enum GlucoseStatus { low, normal, high, veryHigh }

/// ⚠️ ALL blood sugar limits (mg/dL) live here.
/// These are common general targets, used as a starting point. They must be
/// reviewed by the supervisor / medical advisor, since targets differ per patient.
class GlucoseRanges {
  static const int low = 70; // below this = hypoglycaemia
  static const int fastingHigh = 130; // fasting / before a meal: above this = high
  static const int afterMealHigh = 180; // 2h after a meal / bedtime / random
  static const int veryHigh = 250; // above this = very high
  static const int urgentHigh = 300; // show the "contact your doctor" warning

  // Values the app accepts at all (typos like 1450 are refused)
  static const int minValue = 20;
  static const int maxValue = 600;

  static int highFor(GlucoseContext c) =>
      (c == GlucoseContext.fasting || c == GlucoseContext.beforeMeal)
          ? fastingHigh
          : afterMealHigh;

  static GlucoseStatus statusOf(int value, GlucoseContext c) {
    if (value < low) return GlucoseStatus.low;
    if (value >= veryHigh) return GlucoseStatus.veryHigh;
    if (value > highFor(c)) return GlucoseStatus.high;
    return GlucoseStatus.normal;
  }
}

class GlucoseReading {
  final String id;
  final int value; // mg/dL
  final GlucoseContext context;
  final DateTime at;
  final String note;

  const GlucoseReading({
    required this.id,
    required this.value,
    required this.context,
    required this.at,
    this.note = '',
  });

  GlucoseStatus get status => GlucoseRanges.statusOf(value, context);

  Map<String, dynamic> toMap() => {
        'value': value,
        'context': context.name,
        'at': Timestamp.fromDate(at),
        'note': note,
      };

  factory GlucoseReading.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? {};
    return GlucoseReading(
      id: doc.id,
      value: ((d['value'] as num?) ?? 0).toInt(),
      context: GlucoseContext.values.firstWhere(
        (c) => c.name == d['context'],
        orElse: () => GlucoseContext.random,
      ),
      at: (d['at'] as Timestamp?)?.toDate() ?? DateTime.now(),
      note: (d['note'] as String?) ?? '',
    );
  }
}

/// Colors + text keys for each status.
extension GlucoseStatusStyle on GlucoseStatus {
  Color get ink => switch (this) {
        GlucoseStatus.low => const Color(0xFFA1241B),
        GlucoseStatus.normal => const Color(0xFF1F6B45),
        GlucoseStatus.high => const Color(0xFF9A3F0A),
        GlucoseStatus.veryHigh => const Color(0xFFA1241B),
      };
  Color get dot => switch (this) {
        GlucoseStatus.low => const Color(0xFFC0362C),
        GlucoseStatus.normal => const Color(0xFF1F7A4D),
        GlucoseStatus.high => const Color(0xFFD9661A),
        GlucoseStatus.veryHigh => const Color(0xFFC0362C),
      };
  Color get soft => switch (this) {
        GlucoseStatus.low => const Color(0xFFFCE8E6),
        GlucoseStatus.normal => const Color(0xFFE6F4EC),
        GlucoseStatus.high => const Color(0xFFFDEDE3),
        GlucoseStatus.veryHigh => const Color(0xFFFCE8E6),
      };
  String get key => 'g_${name}'; // g_low, g_normal, g_high, g_veryHigh
}
