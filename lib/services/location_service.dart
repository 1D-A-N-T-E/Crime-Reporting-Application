
import 'package:geolocator/geolocator.dart';

class LocationService {
  // Pārbauda, vai ierīcē ir ieslēgts GPS.
  Future<bool> isLocationServiceEnabled() async {
    return await Geolocator.isLocationServiceEnabled();
  }

  // Pārbauda pašreizējo lietotnes atļauju.
  Future<LocationPermission> checkPermission() async {
    return await Geolocator.checkPermission();
  }

  // Pieprasa lietotājam GPS atļauju.
  Future<LocationPermission> requestPermission() async {
    LocationPermission permission =
        await Geolocator.checkPermission();

    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }

    return permission;
  }

  // Iegūst lietotāja pašreizējās koordinātas.
  Future<Position> getCurrentPosition() async {
    return await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        timeLimit: Duration(seconds: 15),
      ),
    );
  }

  // Atver ierīces GPS iestatījumus.
  Future<bool> openLocationSettings() async {
    return await Geolocator.openLocationSettings();
  }

  // Atver lietotnes atļauju iestatījumus.
  Future<bool> openAppSettings() async {
    return await Geolocator.openAppSettings();
  }
}
