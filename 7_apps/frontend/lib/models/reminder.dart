enum ReminderRepeat { never, daily, weekly }

enum ReminderKind { medicine, appointment }

/// One notification the phone shows by itself at [at], even with no internet
/// and the app closed.
class Reminder {
  final int id;
  final ReminderKind kind;
  final String title;
  final String body;
  final DateTime at; // for a repeated one, only its time (and weekday) counts
  final ReminderRepeat repeat;

  /// The day this dose was ticked, so ticking it also clears its notification.
  final String done;

  const Reminder({
    required this.id,
    required this.kind,
    required this.title,
    required this.body,
    required this.at,
    this.repeat = ReminderRepeat.never,
    this.done = '',
  });

  /// Changes only when the phone's copy has to be replaced.
  String get signature {
    final when = switch (repeat) {
      ReminderRepeat.never => at.toIso8601String(),
      ReminderRepeat.daily => 'd${at.hour}:${at.minute}',
      ReminderRepeat.weekly => 'w${at.weekday} ${at.hour}:${at.minute}',
    };
    return '$when|$title|$body|$done';
  }
}
