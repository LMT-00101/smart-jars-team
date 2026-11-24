// material.dart is deprecated in Flutter 3.50 (material_ui); kept by project decision.
// ignore_for_file: deprecated_member_use

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app/app.dart';
import 'app/router.dart';
import 'data/providers.dart';
import 'firebase_options.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  final prefs = await SharedPreferences.getInstance();
  final container = ProviderContainer(
    overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
  );
  // System notifications (shown while the app is open); tapping one opens
  // the notification list.
  try {
    await container
        .read(localNotificationServiceProvider)
        .init(
          onTap: (_) =>
              container.read(routerProvider).push(Routes.notifications),
        );
  } catch (_) {
    // The app works without system notifications.
  }
  runApp(
    UncontrolledProviderScope(
      container: container,
      child: const SmartJarsApp(),
    ),
  );
}
