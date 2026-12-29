import 'dart:math' as math;
import 'pos_location_stub.dart'
    if (dart.library.js_interop) 'pos_location_web.dart' as impl;

class PosGeoPosition {
  const PosGeoPosition({
    required this.latitude,
    required this.longitude,
    this.accuracyMeters = 0,
  });

  final double latitude;
  final double longitude;
  final double accuracyMeters;
}

class PosLocationResult {
  const PosLocationResult({this.position, this.errorMessage});

  final PosGeoPosition? position;
  final String? errorMessage;

  bool get hasPosition => position != null;
}

typedef PosLocationFetcher = Future<PosLocationResult> Function();

abstract final class PosLocationService {
  static Future<PosLocationResult> getCurrentPosition({
    Duration timeout = const Duration(seconds: 10),
  }) {
    return impl.fetchBrowserPosition(timeout: timeout);
  }

  /// Haversine distance in meters between two GPS coordinates.
  static double distanceMeters({
    required double lat1,
    required double lng1,
    required double lat2,
    required double lng2,
  }) {
    const earthRadius = 6371000.0;
    final dLat = _degToRad(lat2 - lat1);
    final dLng = _degToRad(lng2 - lng1);
    final a = math.pow(math.sin(dLat / 2), 2) +
        math.cos(_degToRad(lat1)) *
            math.cos(_degToRad(lat2)) *
            math.pow(math.sin(dLng / 2), 2);
    final c = 2 * math.asin(math.min(1.0, math.sqrt(math.max(0.0, a.toDouble()))));
    return earthRadius * c;
  }

  static String formatDistance(double meters) {
    if (meters >= 1000) {
      return '${(meters / 1000).toStringAsFixed(2)} km';
    }
    return '${meters.round()} m';
  }

  static double _degToRad(double deg) => deg * (math.pi / 180.0);
}
