import 'medicine.dart';

/// Doses ticked on each day: "2026-12-30" -> medicine id -> times.
typedef DoseLog = Map<String, Map<String, List<String>>>;

class DoseDay {
  final DateTime date;
  final int planned; // doses that were due, 0 = none or not followed yet
  final int taken;
  const DoseDay(this.date, this.planned, this.taken);
}

/// How many of the planned doses the patient ticked in the last 7 days.
/// It only knows what was ticked: a dose can be taken and not ticked.
class DoseStats {
  final List<DoseDay> days; // oldest first, today last
  final Map<String, (int taken, int planned)> byMedicine;
  const DoseStats(this.days, this.byMedicine);

  int get planned => days.fold(0, (n, d) => n + d.planned);
  int get taken => days.fold(0, (n, d) => n + d.taken);

  /// A dose isn't counted as missed until an hour after its time.
  static const _grace = Duration(hours: 1);

  /// [firstDay]: the first day anything was ticked. Days before it are left
  /// out, so a patient who has just started doesn't see a week of misses.
  factory DoseStats.of(
      List<Medicine> medicines, DoseLog log, String firstDay, DateTime now) {
    final days = <DoseDay>[];
    final byMedicine = <String, (int, int)>{};
    for (var back = 6; back >= 0; back--) {
      final day = DateTime(now.year, now.month, now.day - back);
      final key = Medicine.dayKey(day);
      var planned = 0, taken = 0;
      if (key.compareTo(firstDay) >= 0) {
        for (final m in medicines) {
          final added = m.createdAt ?? now;
          if (key.compareTo(Medicine.dayKey(added)) < 0) continue;
          if (m.weekday != null && m.weekday != day.weekday) continue;
          final due = m.times.where((t) {
            final p = t.split(':');
            final at = DateTime(day.year, day.month, day.day, int.tryParse(p.first) ?? 0,
                int.tryParse(p.last) ?? 0);
            return !at.isBefore(added) && !at.add(_grace).isAfter(now);
          }).length;
          // By number, not by time: the patient may have moved a dose since
          final ticked = (log[key]?[m.id] ?? const []).length.clamp(0, m.times.length);
          final count = due > ticked ? due : ticked;
          planned += count;
          taken += ticked;
          final (a, b) = byMedicine[m.id] ?? (0, 0);
          byMedicine[m.id] = (a + ticked, b + count);
        }
      }
      days.add(DoseDay(day, planned, taken));
    }
    return DoseStats(days, byMedicine);
  }
}
