import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../models/reminder.dart';

/// Android's side of the reminders (see reminders.dart).
bool get supported => Platform.isAndroid;

final _plugin = FlutterLocalNotificationsPlugin();
Future<void>? _starting;

Future<void> _init() => _starting ??= _start();

Future<void> _start() async {
  // Real time zones, so 8:00 stays 8:00 when the clocks change
  tzdata.initializeTimeZones();
  try {
    final zone = await FlutterTimezone.getLocalTimezone();
    tz.setLocalLocation(tz.getLocation(zone.identifier));
  } catch (_) {
    tz.setLocalLocation(tz.getLocation('Asia/Hebron'));
  }
  await _plugin.initialize(
    settings: const InitializationSettings(
      android: AndroidInitializationSettings('ic_notification'),
    ),
  );
}

AndroidFlutterLocalNotificationsPlugin? get _android => _plugin
    .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();

/// Forgets everything planned. Notifications already on the screen stay.
Future<void> clear() async {
  await _init();
  await _plugin.cancelAllPendingNotifications();
}

/// [channel]: the name shown in the phone's notification settings.
Future<void> schedule(Reminder r, {required String channel}) async {
  await _init();
  final exact = await _android?.canScheduleExactNotifications() ?? false;
  await _plugin.zonedSchedule(
    id: r.id,
    title: r.title,
    body: r.body,
    scheduledDate: tz.TZDateTime.from(r.at, tz.local),
    matchDateTimeComponents: switch (r.repeat) {
      ReminderRepeat.never => null,
      ReminderRepeat.daily => DateTimeComponents.time,
      ReminderRepeat.weekly => DateTimeComponents.dayOfWeekAndTime,
    },
    androidScheduleMode: exact
        ? AndroidScheduleMode.exactAllowWhileIdle
        : AndroidScheduleMode.inexactAllowWhileIdle,
    notificationDetails: NotificationDetails(
      android: AndroidNotificationDetails(
        r.kind.name,
        channel,
        importance: Importance.max,
        priority: Priority.high,
        category: AndroidNotificationCategory.reminder,
        // The medicine's name is private: hidden on a locked screen when the
        // phone is set to hide sensitive notifications
        visibility: NotificationVisibility.private,
        color: const Color(0xFF0B6E8A),
        styleInformation: BigTextStyleInformation(r.body),
      ),
    ),
  );
}

/// Also takes it off the screen if it's showing.
Future<void> cancel(int id) async {
  await _init();
  await _plugin.cancel(id: id);
}

Future<bool> allowed() async {
  await _init();
  return await _android?.areNotificationsEnabled() ?? false;
}

/// Android asks at most twice; after that it answers no by itself.
Future<bool> askPermission() async {
  await _init();
  return await _android?.requestNotificationsPermission() ?? false;
}

Future<void> openSettings() async {
  await _init();
  await _plugin.openAppNotificationSettings();
}
