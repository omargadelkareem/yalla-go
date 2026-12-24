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
    return Geolocator.getPositionStream(locationSettings: settings)
        .firstWhere(isUsable)
        .timeout(const Duration(seconds: 30));
  }
}
