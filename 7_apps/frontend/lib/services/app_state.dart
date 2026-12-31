import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../models/scan_result.dart';
import 'appointment_service.dart';
import 'message_service.dart';
import 'reminders.dart';
import 'scan_service.dart';

/// Holds the app language and the signed-in user's scans.
/// Scans come live from Firestore (patients/{uid}/scans).
class AppState extends ChangeNotifier {
  AppState._();
  static final AppState instance = AppState._();

  Locale locale = const Locale('ar');
  String userName = '';

  /// Lets the side menu (outside the page stack, on wide screens) open pages
  /// and dialogs.
  final navigatorKey = GlobalKey<NavigatorState>();

  /// 'patient' / 'doctor' / 'admin' once known, null when signed out or
  /// still choosing. The side menu on wide screens shows only once it's set.
  String? role;

  /// The patient's open tab (0 home, 1 history, 2 learn, 3 profile), shared
  /// by the bottom bar on phones and the side menu on wide screens.
  int patientTab = 0;
  List<ScanResult> scans = [];
  List<DoctorMessage> messages = [];
  List<Appointment> _appointments = [];

  StreamSubscription<User?>? _authSub;
  StreamSubscription<List<ScanResult>>? _scansSub;
  StreamSubscription<List<DoctorMessage>>? _messagesSub;
  StreamSubscription<List<Appointment>>? _appointmentsSub;

  bool get isArabic => locale.languageCode == 'ar';
  ScanResult? get latest => scans.isEmpty ? null : scans.first;

  /// The patient's appointments that haven't passed, soonest first.
  List<Appointment> get appointments =>
      [for (final a in _appointments) if (a.upcoming) a];
  int get unreadMessages => messages.where((m) => m.unread).length;

  /// Call once in main() after Firebase.initializeApp().
  /// Starts listening to the user's scans on sign-in, clears them on sign-out.
  void init() {
    _authSub ??= FirebaseAuth.instance.authStateChanges().listen((user) {
      _scansSub?.cancel();
      _scansSub = null;
      _messagesSub?.cancel();
      _messagesSub = null;
      _appointmentsSub?.cancel();
      _appointmentsSub = null;
      scans = [];
      messages = [];
      _appointments = [];
      patientTab = 0;
      if (user == null) {
        role = null;
        Reminders.stop();
      }
      notifyListeners();

      if (user == null) return;
      _messagesSub = MessageService.watch(user.uid).listen(
        (list) {
          messages = list;
          notifyListeners();
        },
        onError: (Object e) => debugPrint('Loading messages failed: $e'),
      );
      _appointmentsSub = AppointmentService.watch(user.uid).listen(
        (list) {
          _appointments = list;
          notifyListeners();
        },
        onError: (Object e) => debugPrint('Loading appointments failed: $e'),
      );
      _scansSub = ScanService.watch(user.uid).listen(
        (list) {
          scans = list;
          notifyListeners();
        },
        onError: (Object e) => debugPrint('Loading scans failed: $e'),
      );
    });
  }

  void setPatientTab(int i) {
    if (i == patientTab) return;
    patientTab = i;
    notifyListeners();
  }

  /// Called by AuthGate while it builds, so the redraw waits for the frame.
  void setRole(String? r) {
    if (r == role) return;
    role = r;
    WidgetsBinding.instance.addPostFrameCallback((_) => notifyListeners());
  }

  /// Redraw screens that read something outside this class (e.g. guest status).
  void refresh() => notifyListeners();

  void setLocale(Locale l) {
    locale = l;
    notifyListeners();
  }

  /// Saves to Firestore and returns the scan with its id.
  /// The list updates by itself through the live listener above.
  ScanResult addScan(ScanResult s) {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return s;
    return ScanService.save(user.uid, s);
  }
}
