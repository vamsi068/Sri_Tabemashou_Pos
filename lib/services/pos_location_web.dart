import 'dart:async';
import 'dart:js_interop';
import 'package:web/web.dart' as web;
import 'pos_location_service.dart';

Future<PosLocationResult> fetchBrowserPosition({
  Duration timeout = const Duration(seconds: 10),
}) {
  final completer = Completer<PosLocationResult>();
  try {
    final geo = web.window.navigator.geolocation;
    geo.getCurrentPosition(
      ((web.GeolocationPosition pos) {
        if (completer.isCompleted) return;
        final coords = pos.coords;
        completer.complete(
          PosLocationResult(
            position: PosGeoPosition(
              latitude: coords.latitude.toDouble(),
              longitude: coords.longitude.toDouble(),
              accuracyMeters: coords.accuracy.toDouble(),
            ),
          ),
        );
      }).toJS,
      ((web.GeolocationPositionError err) {
        if (completer.isCompleted) return;
        final msg = switch (err.code) {
          1 => 'Location permission denied. Allow GPS access in your browser or connect to Restaurant Wi-Fi.',
          2 => 'GPS location unavailable on this device. Connect to Restaurant Wi-Fi or move near a window.',
          3 => 'GPS location timed out. Connect to Restaurant Wi-Fi or try again.',
          _ => err.message.isNotEmpty ? err.message : 'Unable to determine GPS location.',
        };
        completer.complete(PosLocationResult(errorMessage: msg));
      }).toJS,
      web.PositionOptions(
        enableHighAccuracy: true,
        timeout: timeout.inMilliseconds,
        maximumAge: 15000,
      ),
    );
  } catch (e) {
    if (!completer.isCompleted) {
      completer.complete(
        PosLocationResult(errorMessage: 'Browser geolocation is unavailable: $e'),
      );
    }
  }

  return completer.future.timeout(
    timeout + const Duration(seconds: 2),
    onTimeout: () => const PosLocationResult(
      errorMessage: 'GPS lookup timed out. Connect to Restaurant Wi-Fi or try again.',
    ),
  );
}
