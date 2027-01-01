import 'package:geolocator/geolocator.dart';
import 'package:immich_mobile/domain/models/place_sort.dart';

class PlacesLocationService {
  const PlacesLocationService();

  Future<GeoPoint?> currentLocation() async {
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        return null;
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied || permission == LocationPermission.deniedForever) {
        return null;
      }

      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.medium,
          distanceFilter: 0,
          timeLimit: Duration(seconds: 8),
        ),
      );
      return GeoPoint(latitude: position.latitude, longitude: position.longitude);
    } catch (_) {
      return null;
    }
  }
}
