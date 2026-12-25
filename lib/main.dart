import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

import 'package:get_storage/get_storage.dart';
import 'core/session/rider_session.dart';
import 'app.dart';
import 'core/notifications/ride_notifications.dart';
import 'firebase_options.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
  await GetStorage.init();
  RiderSession.hydrate();
  try { await RideNotifications.init(); } catch (_) {}
  runApp(const YallaGoApp());
}
