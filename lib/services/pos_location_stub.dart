import 'pos_location_service.dart';

/// Non-web / VM test stub for geolocation.
Future<PosLocationResult> fetchBrowserPosition({
  Duration timeout = const Duration(seconds: 10),
}) async {
  return const PosLocationResult(
    errorMessage: 'GPS location is only available in browser/device sessions.',
  );
}
