import 'package:geolocator/geolocator.dart';

import '../env/env.dart';

/// Native iOS & Android GPS position resolver via `geolocator`.
/// Falls back cleanly during VM unit/widget tests (`APP_ENV=test`).
Future<({bool ok, double? lat, double? lng, String? error})?>
    getPlatformCurrentPosition() async {
  if (Env.appEnv == 'test') {
    return (
      ok: false,
      lat: null,
      lng: null,
      error: 'Location unavailable in test mode.',
    );
  }

  try {
    final serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      return (
        ok: false,
        lat: null,
        lng: null,
        error: 'Location services are disabled on this device.',
      );
    }

    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied) {
      return (
        ok: false,
        lat: null,
        lng: null,
        error: 'Location permission was denied.',
      );
    }
    if (permission == LocationPermission.deniedForever) {
      return (
        ok: false,
        lat: null,
        lng: null,
        error: 'Location permission is permanently denied in device settings.',
      );
    }

    final position = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.medium,
        timeLimit: Duration(seconds: 10),
      ),
    );
    return (
      ok: true,
      lat: position.latitude,
      lng: position.longitude,
      error: null,
    );
  } catch (e) {
    return (
      ok: false,
      lat: null,
      lng: null,
      error: 'Unable to detect your location: $e',
    );
  }
}
