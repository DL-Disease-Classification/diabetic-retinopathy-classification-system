import '../models/reminder.dart';

/// Web: a browser can't keep a notification for later, so there are none.
bool get supported => false;

Future<void> clear() async {}
Future<void> schedule(Reminder r, {required String channel}) async {}
Future<void> cancel(int id) async {}
Future<bool> allowed() async => false;
Future<bool> askPermission() async => false;
Future<void> openSettings() async {}
