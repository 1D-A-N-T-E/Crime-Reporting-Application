import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import '../../services/location_service.dart';
import '../../widgets/app_navigation_bar.dart';

class MapScreen extends StatefulWidget {
  const MapScreen({super.key});

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen>
    with WidgetsBindingObserver {
  final LocationService _locationService = LocationService();
  final MapController _mapController = MapController();

  bool _isCheckingLocation = true;
  bool _hasLocationPermission = false;
  bool _isLocationServiceEnabled = false;
  bool _isUpdatingLocation = false;
  Position? _currentPosition;
  String? _locationError;

  @override
  void initState() {
  super.initState();
  WidgetsBinding.instance.addObserver(this);
  _checkLocation();
}
@override
void didChangeAppLifecycleState(AppLifecycleState state) {
  if (state == AppLifecycleState.resumed) {
    _checkLocation();
  }
}

@override
void dispose() {
  WidgetsBinding.instance.removeObserver(this);
  super.dispose();
}
Future<void> _openLocationSettings() async {
  await _locationService.openLocationSettings();
}
Future<void> _refreshCurrentLocation() async {
  if (_isUpdatingLocation) return;

  setState(() {
    _isUpdatingLocation = true;
  });

  try {
    // Iegūstam aktuālās GPS koordinātas.
    final position =
        await _locationService.getCurrentPosition();

    if (!mounted) return;

    setState(() {
      _currentPosition = position;
    });

    // Centrējam karti uz lietotāja atrašanās vietu.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        try {
          _mapController.move(
            LatLng(position.latitude, position.longitude),
            16,
          );
        } catch (_) {}
      }
    });
  } catch (e) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Neizdevās noteikt atrašanās vietu.'),
      ),
    );
  } finally {
    if (mounted) {
      setState(() {
        _isUpdatingLocation = false;
      });
    }
  }
}
Future<void> _openAppSettings() async {
  await _locationService.openAppSettings();
}
  Future<void> _checkLocation() async {
    setState(() {
      _isCheckingLocation = true;
      _locationError = null;
    });

    try {
      // 1. Pārbaudām, vai ierīcē GPS ir ieslēgts.
      final serviceEnabled =
          await _locationService.isLocationServiceEnabled();

      if (!mounted) return;

      _isLocationServiceEnabled = serviceEnabled;

      if (!serviceEnabled) {
        setState(() {
          _hasLocationPermission = false;
          _isCheckingLocation = false;
        });
        return;
      }

      // 2. Pārbaudām GPS atļauju.
      var permission = await _locationService.checkPermission();

      if (permission == LocationPermission.denied) {
        permission = await _locationService.requestPermission();
      }

      if (!mounted) return;

      // 3. Pārbaudām, vai atļauja ir piešķirta.
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        setState(() {
          _hasLocationPermission = false;
          _isCheckingLocation = false;
        });
        return;
      }

      // 4. Iegūstam lietotāja koordinātas.
      final position = await _locationService.getCurrentPosition();

      if (!mounted) return;

      setState(() {
        _currentPosition = position;
        _hasLocationPermission = true;
        _isCheckingLocation = false;
      });

      // Pārvietojam karti uz lietotāja atrašanās vietu drošā veidā.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          try {
            _mapController.move(
              LatLng(position.latitude, position.longitude),
              14,
            );
          } catch (_) {}
        }
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _locationError = 'Neizdevās iegūt atrašanās vietu.';
        _hasLocationPermission = false;
        _isCheckingLocation = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final initialCenter = _currentPosition != null
        ? LatLng(_currentPosition!.latitude, _currentPosition!.longitude)
        : const LatLng(56.9496, 24.1052);

    return Scaffold(
      appBar: AppBar(
        title: const Text('SafeZone karte'),
      ),
      body: Stack(
        children: [
          FlutterMap(
            mapController: _mapController,
            options: MapOptions(
              initialCenter: initialCenter,
              initialZoom: 12,
              minZoom: 3.0,
              maxZoom: 18.0,
              interactionOptions: const InteractionOptions(
                flags: InteractiveFlag.all,
              ),
            ),
            children: [
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'com.example.test1',
                minZoom: 3.0,
                maxZoom: 18.0,
              ),
              if (_currentPosition != null)
                MarkerLayer(
                  markers: [
                    Marker(
                      point: LatLng(
                        _currentPosition!.latitude,
                        _currentPosition!.longitude,
                      ),
                      width: 40,
                      height: 40,
                      child: const Icon(
                        Icons.my_location,
                        color: Colors.blue,
                        size: 30,
                      ),
                    ),
                  ],
                ),
              const RichAttributionWidget(
                attributions: [
                  TextSourceAttribution('OpenStreetMap contributors'),
                ],
              ),
            ],
          ),
          if (_isCheckingLocation)
            const Positioned.fill(
              child: ColoredBox(
                color: Colors.black26,
                child: Center(
                  child: CircularProgressIndicator(),
                ),
              ),
            ),
          if (!_isCheckingLocation &&
              (!_hasLocationPermission ||
                  !_isLocationServiceEnabled ||
                  _locationError != null))
            _buildLocationOverlay(),
        ],
      ),
      floatingActionButton: (_hasLocationPermission &&
              _isLocationServiceEnabled &&
              !_isCheckingLocation)
          ? FloatingActionButton(
              heroTag: 'currentLocationButton',
              onPressed:
                  _isUpdatingLocation ? null : _refreshCurrentLocation,
              backgroundColor: Theme.of(context).colorScheme.surface,
              foregroundColor: Theme.of(context).colorScheme.primary,
              elevation: 4,
              child: _isUpdatingLocation
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                      ),
                    )
                  : const Icon(
                      Icons.my_location,
                      size: 25,
                    ),
            )
          : null,
      bottomNavigationBar: const AppNavigationBar(selectedIndex: 1),
    );
  }
  Widget _buildLocationOverlay() {
  final bool gpsDisabled = !_isLocationServiceEnabled;
  final bool permissionDenied =
      !_hasLocationPermission && !gpsDisabled;

  final String title = gpsDisabled
      ? 'Ieslēdz GPS'
      : 'Nepieciešama atrašanās vietas atļauja';

  final String description = gpsDisabled
      ? 'Lai izmantotu SafeZone karti, nepieciešams ieslēgt atrašanās vietas noteikšanu savā ierīcē.'
      : 'SafeZone nepieciešama atļauja izmantot jūsu atrašanās vietu, lai attēlotu karti un tuvumā esošos notikumus.';

  return Positioned.fill(
    child: Container(
      color: Theme.of(context).scaffoldBackgroundColor,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                gpsDisabled
                    ? Icons.location_off
                    : Icons.location_on,
                size: 76,
                color: Theme.of(context).colorScheme.primary,
              ),
              const SizedBox(height: 24),
              Text(
                title,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                description,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 15,
                  color: Colors.grey,
                ),
              ),
              const SizedBox(height: 28),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: gpsDisabled
                      ? _openLocationSettings
                      : _openAppSettings,
                  icon: const Icon(Icons.settings),
                  label: Text(
                    gpsDisabled
                        ? 'Ieslēgt GPS'
                        : 'Atvērt atļauju iestatījumus',
                  ),
                ),
              ),
              const SizedBox(height: 12),
              TextButton(
                onPressed: _checkLocation,
                child: const Text('Pārbaudīt vēlreiz'),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
}
