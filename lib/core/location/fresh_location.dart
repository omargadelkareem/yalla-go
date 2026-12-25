import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

class FreshLocation {
  FreshLocation._();

  static bool isUsable(Position position) =>
      position.latitude.isFinite &&
      position.longitude.isFinite &&
      position.accuracy > 0 &&
      position.accuracy <= 50 &&
      DateTime.now().difference(position.timestamp).abs() <=
          const Duration(seconds: 20);

  static Future<Position> acquire() async {
    final LocationSettings settings =
        !kIsWeb && defaultTargetPlatform == TargetPlatform.android
            ? AndroidSettings(
                accuracy: LocationAccuracy.best,
                distanceFilter: 0,
                forceLocationManager: true,
              )
            : const LocationSettings(
                accuracy: LocationAccuracy.best,
                distanceFilter: 0,
              );
    final result = Completer<Position>();
    final subscription = Geolocator.getPositionStream(locationSettings: settings).listen(
      (position) {
        if (isUsable(position) && !result.isCompleted) result.complete(position);
      },
      onError: (Object error) {
        if (!result.isCompleted) result.completeError(error);
      },
      onDone: () {
        if (!result.isCompleted) result.completeError(StateError('GPS unavailable'));
      },
    );
    try {
      return await result.future.timeout(const Duration(seconds: 30));
    } finally {
      await subscription.cancel();
    }
  }
}
