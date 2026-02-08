import 'package:geolocator/geolocator.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:geocoding/geocoding.dart';

class LocationService {
  static final LocationService _instance = LocationService._internal();
  factory LocationService() => _instance;
  LocationService._internal();

  Position? _currentLocation;
  String? _currentAddress;

  // Check and request location permissions
  Future<bool> _checkAndRequestPermissions() async {
    try {
      // Check location service status
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        // You can show a dialog or request to enable location services
        return false;
      }

      // Check location permission status
      LocationPermission permission = await Geolocator.checkPermission();

      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          return false;
        }
      }

      if (permission == LocationPermission.deniedForever) {
        // Permission permanently denied, open app settings
        return false;
      }

      return permission == LocationPermission.always ||
          permission == LocationPermission.whileInUse;
    } catch (e) {
      print('Error checking permissions: $e');
      return false;
    }
  }

  // Get current location with permissions check
  Future<Position?> getCurrentLocation() async {
    try {
      // Check and request permissions
      final hasPermission = await _checkAndRequestPermissions();
      if (!hasPermission) {
        throw Exception('Location permission denied');
      }

      // Get current location with desired accuracy
      _currentLocation = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.best,
      );

      return _currentLocation;
    } catch (e) {
      print('Error getting location: $e');

      // Fallback: try to get last known location
      try {
        _currentLocation = await Geolocator.getLastKnownPosition();
        return _currentLocation;
      } catch (e2) {
        print('Error getting last known location: $e2');
        rethrow;
      }
    }
  }

  // Convert coordinates to address
  Future<String?> getAddressFromCoordinates(double lat, double lng) async {
    try {
      final places = await placemarkFromCoordinates(lat, lng);
      if (places.isNotEmpty) {
        final place = places.first;

        // Build address string
        List<String> addressParts = [];
        if (place.street != null && place.street!.isNotEmpty) {
          addressParts.add(place.street!);
        }
        if (place.subLocality != null && place.subLocality!.isNotEmpty) {
          addressParts.add(place.subLocality!);
        }
        if (place.locality != null && place.locality!.isNotEmpty) {
          addressParts.add(place.locality!);
        }
        if (place.postalCode != null && place.postalCode!.isNotEmpty) {
          addressParts.add(place.postalCode!);
        }
        if (place.country != null && place.country!.isNotEmpty) {
          addressParts.add(place.country!);
        }

        _currentAddress = addressParts.join(', ');
        return _currentAddress;
      }
      return null;
    } catch (e) {
      print('Error converting coordinates to address: $e');
      return null;
    }
  }

  // Get current address (combines location and geocoding)
  Future<String?> getCurrentAddress() async {
    try {
      final location = await getCurrentLocation();
      if (location != null) {
        return await getAddressFromCoordinates(
            location.latitude,
            location.longitude
        );
      }
      return null;
    } catch (e) {
      print('Error getting current address: $e');
      return null;
    }
  }

  // Get just the coordinates without address
  Future<({double lat, double lng})?> getCoordinates() async {
    try {
      final location = await getCurrentLocation();
      if (location != null) {
        return (lat: location.latitude, lng: location.longitude);
      }
      return null;
    } catch (e) {
      print('Error getting coordinates: $e');
      return null;
    }
  }

  // Calculate distance between two coordinates in meters
  Future<double> calculateDistance(
      double startLat,
      double startLng,
      double endLat,
      double endLng
      ) async {
    return Geolocator.distanceBetween(startLat, startLng, endLat, endLng);
  }

  // Listen to location updates (for real-time tracking)
  Stream<Position> getLocationStream() {
    // CORRECTED: geolocator 11.0.0 uses LocationSettings
    return Geolocator.getPositionStream(
      locationSettings: LocationSettings(
        accuracy: LocationAccuracy.best,
        distanceFilter: 10, // Update every 10 meters
      ),
    );
  }

  // Check if we have cached location
  bool hasCachedLocation() => _currentLocation != null;
  Position? get cachedLocation => _currentLocation;
  String? get cachedAddress => _currentAddress;

  // Clear cached location
  void clearCache() {
    _currentLocation = null;
    _currentAddress = null;
  }

  // Check if location permission is granted
  Future<bool> isLocationPermissionGranted() async {
    LocationPermission permission = await Geolocator.checkPermission();
    return permission == LocationPermission.always ||
        permission == LocationPermission.whileInUse;
  }

  // Check if location service is enabled
  Future<bool> isLocationServiceEnabled() async {
    return await Geolocator.isLocationServiceEnabled();
  }

  // Open app settings for permission
  Future<void> openAppSettingsForPermission() async {
    await openAppSettings();
  }
}