import 'dart:async';

import 'package:flutter/material.dart';

import '../l10n/app_strings.dart';
import '../models/medicine.dart';
import '../models/reminder.dart';
import '../widgets/medicine_widgets.dart' show medicineAmount, medicineLabel;
import 'app_state.dart';
import 'appointment_service.dart';
import 'health_service.dart';
import 'reminders_stub.dart' if (dart.library.io) 'reminders_io.dart' as phone;

/// Notifications for the patient's medicines and appointments (Android only).
///
/// The phone keeps the times and rings by itself: free, and no internet
/// needed. It learns about a change when the app is open, so an appointment
/// the doctor sets shows up here the next time the patient opens the app.
class Reminders {
  static bool get supported => phone.supported;

  static String? _uid;
  static StreamSubscription<List<Medicine>>? _sub;
  static AppLifecycleListener? _life;
  static List<Medicine>? _medicines;

  /// What the phone has now: id -> signature. Null = not known yet.
  static Map<int, String>? _onPhone;

  /// One change at a time, in order.
  static Future<void> _queue = Future.value();
  static void _run(Future<void> Function() work) {
    _queue = _queue
        .then((_) => work())
        .catchError((Object e) => debugPrint('Reminders failed: $e'));
  }

  /// Called when the patient's pages open. Safe to call again.
  static void start(String uid) {
    if (!supported || _uid == uid) return;
    _detach();
    _uid = uid;
    _sub = HealthService.watchMedicines(uid).listen(
      (list) {
        _medicines = list;
        _sync();
      },
      onError: (Object e) => debugPrint('Loading medicines failed: $e'),
    );
    AppState.instance.addListener(_sync); // appointments and language
    _life = AppLifecycleListener(onResume: _sync); // maybe a new day
  }

  /// On sign-out: the next person on this phone must not get them.
  static void stop() {
    if (!supported) return;
    _detach();
    _run(phone.clear);
  }

  static void _detach() {
    _sub?.cancel();
    _sub = null;
    _life?.dispose();
    _life = null;
    AppState.instance.removeListener(_sync);
    _uid = null;
    _medicines = null;
    _onPhone = null;
  }

  static Future<bool> allowed() => phone.allowed();

  /// Asks for permission. If Android won't ask any more, opens its settings.
  static Future<bool> allow() async {
    if (await phone.allowed()) return true;
    final clock = Stopwatch()..start();
    if (await phone.askPermission()) return true;
    // A "no" this fast didn't come from a person: Android showed no question
    if (clock.elapsedMilliseconds < 500) await phone.openSettings();
    return false;
  }

  /// First medicine added: ask once, without opening the settings.
  static Future<void> askOnce() async {
    if (!supported) return;
    try {
      if (!await phone.allowed()) await phone.askPermission();
    } catch (e) {
      debugPrint('Asking for notifications failed: $e');
    }
  }

  /// A test notification in 10 seconds, enough time to close the app.
  static Future<void> test() {
    final s = S(AppState.instance.locale);
    return phone.schedule(
      Reminder(
        id: 1,
        kind: ReminderKind.medicine,
        title: s.t('rem_test_title'),
        body: s.t('rem_test_body'),
        at: DateTime.now().add(const Duration(seconds: 10)),
      ),
      channel: s.t('med_title'),
    );
  }

  // ----- The plan -----

  /// Sends the phone only what changed.
  static void _sync() => _run(() async {
        final uid = _uid;
        final medicines = _medicines;
        if (uid == null || medicines == null) return;
        final s = S(AppState.instance.locale);
        final plan = {
          for (final r in [
            ..._forMedicines(s, medicines, DateTime.now()),
            ..._forAppointments(s, AppState.instance.appointments, DateTime.now()),
          ])
            r.id: r,
        };
        if (_onPhone == null) {
          await phone.clear(); // left from the last time the app was open
          _onPhone = {};
        }
        final now = _onPhone!;
        for (final id in now.keys.toList()) {
          if (plan[id]?.signature != now[id]) {
            await phone.cancel(id);
            now.remove(id);
          }
        }
        for (final r in plan.values) {
          if (now.containsKey(r.id)) continue;
          await phone.schedule(r,
              channel: s.t(r.kind == ReminderKind.medicine ? 'med_title' : 'appt_title'));
          now[r.id] = r.signature;
        }
      });

  static List<Reminder> _forMedicines(S s, List<Medicine> medicines, DateTime now) {
    final out = <Reminder>[];
    for (final m in medicines) {
      final amount = medicineAmount(s, m);
      final body = [
        [medicineLabel(m), if (amount.isNotEmpty) amount, if (m.dose.isNotEmpty) m.dose]
            .join(' · '),
        s.t('rem_med_tick'),
      ].join('\n');
      for (final time in m.times) {
        final p = time.split(':');
        final hour = int.tryParse(p.first) ?? 0;
        final minute = int.tryParse(p.last) ?? 0;
        final taken = m.takenToday.contains(time);
        final today = DateTime(now.year, now.month, now.day, hour, minute);
        // 8 numbers for each dose: 0 repeats, 1 to 7 are single days
        final base = _hash('${m.id}|$time') * 8;

        Reminder make(int n, DateTime at, ReminderRepeat repeat) => Reminder(
              id: base + n,
              kind: ReminderKind.medicine,
              title: s.t('rem_med_title'),
              body: body,
              at: at,
              repeat: repeat,
              done: taken ? Medicine.dayKey(now) : '',
            );

        if (taken && today.isAfter(now)) {
          // Taken early. A repeated one would still ring today and invite a
          // second dose, so plan the next days one by one. Back to repeating
          // the next time the app is open after that hour.
          final step = m.weekday == null ? 1 : 7;
          for (var n = 1; n <= (m.weekday == null ? 7 : 4); n++) {
            out.add(make(
                n,
                DateTime(now.year, now.month, now.day + n * step, hour, minute),
                ReminderRepeat.never));
          }
        } else if (m.weekday == null) {
          out.add(make(0, today, ReminderRepeat.daily));
        } else {
          final ahead = (m.weekday! - now.weekday) % 7;
          out.add(make(0, DateTime(now.year, now.month, now.day + ahead, hour, minute),
              ReminderRepeat.weekly));
        }
      }
    }
    return out;
  }

  /// The day before and two hours before.
  static List<Reminder> _forAppointments(S s, List<Appointment> list, DateTime now) {
    final out = <Reminder>[];
    for (final a in list) {
      if (a.cancelled) continue;
      final body = [
        '${s.t('weekday_${a.at.weekday}')} ${_clock(a.at, s.isArabic)}',
        s.t('appt_type_${a.type.name}'),
        if (a.doctorName.isNotEmpty) s.t('by_doctor').replaceAll('{name}', a.doctorName),
        if (a.note.isNotEmpty) a.note,
      ].join(' · ');
      for (final (key, at) in [
        ('rem_appt_day', DateTime(a.at.year, a.at.month, a.at.day - 1, a.at.hour, a.at.minute)),
        ('rem_appt_soon', a.at.subtract(const Duration(hours: 2))),
      ]) {
        if (!at.isAfter(now)) continue;
        out.add(Reminder(
          id: _hash('$key|${a.id}') * 8,
          kind: ReminderKind.appointment,
          title: s.t(key),
          body: body,
          at: at,
        ));
      }
    }
    return out;
  }

  /// "10:00 AM" without a screen to ask for the format.
  static String _clock(DateTime d, bool arabic) {
    final hour = d.hour % 12 == 0 ? 12 : d.hour % 12;
    final half = arabic ? (d.hour < 12 ? 'ص' : 'م') : (d.hour < 12 ? 'AM' : 'PM');
    return '$hour:${d.minute.toString().padLeft(2, '0')} $half';
  }

  /// The same number for the same text every time (hashCode doesn't promise
  /// that). Below 2^28, so eight times it still fits an Android id.
  static int _hash(String text) {
    var h = 7;
    for (final c in text.codeUnits) {
      h = (h * 31 + c) & 0x0fffffff;
    }
    return h;
  }
}
