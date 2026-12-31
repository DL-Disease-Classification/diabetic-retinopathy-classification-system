import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'firebase_options.dart';
import 'screens/auth_gate.dart';
import 'services/app_state.dart';
import 'theme/app_theme.dart';
import 'widgets/app_frame.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  AppState.instance.init(); // start syncing scans with Firestore
  runApp(const RetinaCareApp());
}

class RetinaCareApp extends StatelessWidget {
  const RetinaCareApp({super.key});

  @override
  Widget build(BuildContext context) {
    final state = AppState.instance;
    // Rebuilds the whole app when the language changes.
    return ListenableBuilder(
      listenable: state,
      builder: (context, _) => MaterialApp(
        title: 'Retinara',
        navigatorKey: state.navigatorKey,
        debugShowCheckedModeBanner: false,
        locale: state.locale,
        supportedLocales: const [Locale('ar'), Locale('en')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        theme: AppTheme.light(state.locale),
        // Follow the phone's text size setting (for weak eyesight),
        // but cap it so screens don't break.
        // On a computer screen the app sits in a centered column.
        builder: (context, child) => AppFrame(
          child: MediaQuery.withClampedTextScaling(
            minScaleFactor: 1.0,
            maxScaleFactor: 1.3,
            child: child!,
          ),
        ),
        // AuthGate decides which screen to show based on login + role.
        home: const AuthGate(),
      ),
    );
  }
}
