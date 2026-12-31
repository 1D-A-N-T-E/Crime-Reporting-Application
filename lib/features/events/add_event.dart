import 'dart:convert';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../services/event_type_service.dart';
import '../../services/location_service.dart';
import '../../services/report_service.dart';
import '../../widgets/app_navigation_bar.dart';
import '../../widgets/report_category_widget.dart';
import '../models/event_type.dart';

class AddEvent extends StatefulWidget {
  const AddEvent({super.key, this.initialEventType});

  final EventType? initialEventType;

  @override
  State<AddEvent> createState() => _AddEventState();
}

class _AddEventState extends State<AddEvent> {
  final _eventTypeService = EventTypeService();
  final _reportService = ReportService();
  final _locationService = LocationService();
  final _addressController = TextEditingController();
  final _mapController = MapController();

  late final Future<List<EventType>> _eventTypesFuture;

  EventType? selectedEventType;
  bool _sending = false;

  LatLng? _userGpsLocation;
  LatLng? _selectedPoint;
  bool _isLoadingGps = true;
  String? _locationError;
  bool _isGeocoding = false;
  double _distanceFromGps = 0.0;
  int? _selectedCountryId;
  int _geocodeRequestId = 0;

  @override
  void initState() {
    super.initState();
    selectedEventType = widget.initialEventType;
    _eventTypesFuture = _eventTypeService.getEventTypes();
    _initUserLocation();
  }

  @override
  void dispose() {
    _addressController.dispose();
    super.dispose();
  }

  Future<void> _initUserLocation() async {
    setState(() => _isLoadingGps = true);
    try {
      final pos = await _locationService.getCurrentPosition();
      final latLng = LatLng(pos.latitude, pos.longitude);
      if (mounted) {
        setState(() {
          _userGpsLocation = latLng;
          _selectedPoint = latLng;
          _distanceFromGps = 0.0;
          _isLoadingGps = false;
          _locationError = null;
        });
        _reverseGeocode(latLng);
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _userGpsLocation = null;
          _selectedPoint = null;
          _isLoadingGps = false;
          _locationError = 'Neizdevās noteikt GPS atrašanās vietu. Ieslēdz lokāciju un mēģini vēlreiz.';
        });
      }
    }
  }

  void _onMapTap(LatLng tapPoint) {
    if (_userGpsLocation == null) return;

    final distanceMeters = Geolocator.distanceBetween(
      _userGpsLocation!.latitude,
      _userGpsLocation!.longitude,
      tapPoint.latitude,
      tapPoint.longitude,
    );

    if (distanceMeters > 300) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Notikuma vieta drīkst būt ne tālāk par 300m no tavas atrašanās vietas!',
          ),
          duration: Duration(seconds: 2),
        ),
      );

      // Ierobežojam punktu uz 300m rādiusa robežas
      final bearing = Geolocator.bearingBetween(
        _userGpsLocation!.latitude,
        _userGpsLocation!.longitude,
        tapPoint.latitude,
        tapPoint.longitude,
      );

      final distanceInKm = 0.295;
      final earthRadius = 6371.0;
      final lat1 = _userGpsLocation!.latitude * (pi / 180);
      final lon1 = _userGpsLocation!.longitude * (pi / 180);
      final brng = bearing * (pi / 180);

      final lat2 = asin(sin(lat1) * cos(distanceInKm / earthRadius) +
          cos(lat1) * sin(distanceInKm / earthRadius) * cos(brng));
      final lon2 = lon1 +
          atan2(sin(brng) * sin(distanceInKm / earthRadius) * cos(lat1),
              cos(distanceInKm / earthRadius) - sin(lat1) * sin(lat2));

      final clampedLatLng = LatLng(lat2 * (180 / pi), lon2 * (180 / pi));

      setState(() {
        _selectedPoint = clampedLatLng;
        _distanceFromGps = 295.0;
      });
      _reverseGeocode(clampedLatLng);
      return;
    }

    setState(() {
      _selectedPoint = tapPoint;
      _distanceFromGps = distanceMeters;
    });
    _reverseGeocode(tapPoint);
  }

  Future<void> _reverseGeocode(LatLng point) async {
    if (!mounted) return;
    final requestId = ++_geocodeRequestId;
    setState(() => _isGeocoding = true);
    try {
      final url = Uri.parse(
        'https://nominatim.openstreetmap.org/reverse?format=jsonv2&lat=${point.latitude}&lon=${point.longitude}',
      );
      final response = await http.get(
        url,
        headers: {'User-Agent': 'SafeZoneApp/1.0 (com.example.test1)'},
      );
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        final addressMap = data['address'] as Map<String, dynamic>?;
        final countryCode = addressMap?['country_code']?.toString().toUpperCase();
        int? countryId;
        if (countryCode != null && countryCode.length == 2) {
          final country = await Supabase.instance.client
              .from('countries')
              .select('id')
              .eq('iso2', countryCode)
              .maybeSingle();
          final rawCountryId = country?['id'];
          if (rawCountryId is num) countryId = rawCountryId.toInt();
        }

        String road = addressMap?['road'] ?? addressMap?['pedestrian'] ?? addressMap?['suburb'] ?? '';
        String house = addressMap?['house_number'] ?? '';
        String city = addressMap?['city'] ?? addressMap?['town'] ?? addressMap?['village'] ?? '';

        String result = [
          if (road.isNotEmpty) '$road $house'.trim(),
          if (city.isNotEmpty) city,
        ].join(', ');

        if (result.isEmpty) {
          result = data['display_name'] ?? '${point.latitude.toStringAsFixed(4)}, ${point.longitude.toStringAsFixed(4)}';
        }

        if (mounted && requestId == _geocodeRequestId) {
          setState(() {
            _addressController.text = result;
            _selectedCountryId = countryId;
          });
        }
      }
    } catch (_) {
    } finally {
      if (mounted && requestId == _geocodeRequestId) {
        setState(() => _isGeocoding = false);
      }
    }
  }

  Future<void> _chooseEventType() async {
    final result = await context.push<Object?>('/events');
    if (!mounted || result is! EventType) return;
    setState(() => selectedEventType = result);
  }

  Future<void> _sendReport() async {
    final eventType = selectedEventType;
    if (eventType == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Vispirms izvēlies notikuma veidu.')),
      );
      return;
    }
    if (_sending) return;

    final gpsLocation = _userGpsLocation;
    final eventLocation = _selectedPoint;
    if (gpsLocation == null || eventLocation == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Lai nosūtītu brīdinājumu, nepieciešama GPS atrašanās vieta.')),
      );
      return;
    }
    final distanceFromReporter = Geolocator.distanceBetween(
      gpsLocation.latitude,
      gpsLocation.longitude,
      eventLocation.latitude,
      eventLocation.longitude,
    );
    if (distanceFromReporter > 300) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Notikuma vietai jābūt ne tālāk par 300 m no tavas GPS atrašanās vietas.')),
      );
      return;
    }

    if (Supabase.instance.client.auth.currentUser == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Lai nosūtītu brīdinājumu, vispirms pieslēdzies.'),
        ),
      );
      context.go('/login');
      return;
    }

    final locationText = _addressController.text.trim().isEmpty
        ? 'Atrašanās vieta nav norādīta'
        : _addressController.text.trim();

    if (_isGeocoding) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Notiek atrašanās vietas noteikšana. Mēģini vēlreiz pēc brīža.')),
      );
      return;
    }

    var countryId = _selectedCountryId;
    if (countryId == null) {
      try {
        final profile = await Supabase.instance.client
            .from('Users')
            .select('country_id')
            .eq('id', Supabase.instance.client.auth.currentUser!.id)
            .maybeSingle();
        final value = profile?['country_id'];
        if (value is num) countryId = value.toInt();
      } catch (_) {}
    }
    if (countryId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Neizdevās noteikt valsti šai atrašanās vietai. Pārbaudi, vai valstu sarakstā ir iekļauta šī valsts.')),
      );
      return;
    }

    setState(() => _sending = true);
    try {
      await _reportService.addReport(
        title: eventType.name.isEmpty ? eventType.code : eventType.name,
        description: eventType.description ?? '',
        category: eventType.code,
        location: locationText,
        countryId: countryId,
        eventTypeId: eventType.id,
        latitude: eventLocation.latitude,
        longitude: eventLocation.longitude,
      );

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Brīdinājums nosūtīts!')),
      );
      context.go('/');
    } on PostgrestException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Neizdevās nosūtīt brīdinājumu: ${error.message}')),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Neizdevās nosūtīt brīdinājumu: $error')),
      );
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Widget _buildEventTypeChoices(double availableWidth) {
    final tileWidth = (availableWidth - 32) / 2;

    return FutureBuilder<List<EventType>>(
      future: _eventTypesFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(20),
              child: CircularProgressIndicator(),
            ),
          );
        }

        if (snapshot.hasError) {
          return Text(
            'Neizdevās ielādēt notikumu veidus: ${snapshot.error}',
            style: const TextStyle(color: Colors.redAccent),
          );
        }

        final types = snapshot.data ?? const <EventType>[];
        if (types.isEmpty) {
          return const Text(
            'Nav pieejamu notikumu veidu.',
            style: TextStyle(color: Colors.white70),
          );
        }

        final suggestions = types.take(3).toList();
        return Wrap(
          spacing: 12,
          runSpacing: 10,
          children: [
            ...suggestions.map(
              (eventType) => ReportCategoryWidget(
                width: tileWidth,
                height: 88,
                icon: eventType.iconData,
                teksts: eventType.name.isEmpty ? eventType.code : eventType.name,
                color: eventType.displayColor,
                selected: selectedEventType?.id == eventType.id,
                onTap: () => setState(() => selectedEventType = eventType),
              ),
            ),
            ReportCategoryWidget(
              width: tileWidth,
              height: 88,
              icon: Icons.more_horiz,
              teksts: 'Citi',
              color: Colors.blueGrey,
              onTap: _chooseEventType,
            ),
          ],
        );
      },
    );
  }

  Widget _buildLocationPicker() {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color.fromARGB(96, 50, 47, 47),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Notikuma atrašanās vieta',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white),
              ),
              IconButton(
                icon: const Icon(Icons.my_location, color: Colors.blueAccent, size: 20),
                tooltip: 'Iestatīt manu pašreizējo vietu',
                onPressed: _initUserLocation,
              ),
            ],
          ),
          const Text(
            'Lūdzu, novieto punktu kartē (līdz 300 m no tavas GPS pozīcijas):',
            style: TextStyle(fontSize: 13, color: Colors.white70),
          ),
          const SizedBox(height: 10),

          // Kartes logi
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: SizedBox(
              height: 220,
              child: _isLoadingGps
                  ? const Center(child: CircularProgressIndicator())
                  : _userGpsLocation == null
                      ? Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                _locationError ?? 'Nepieciešama GPS atrašanās vieta.',
                                textAlign: TextAlign.center,
                                style: const TextStyle(color: Colors.white70),
                              ),
                              TextButton.icon(
                                onPressed: _initUserLocation,
                                icon: const Icon(Icons.refresh),
                                label: const Text('Mēģināt vēlreiz'),
                              ),
                            ],
                          ),
                        )
                      : FlutterMap(
                      mapController: _mapController,
                      options: MapOptions(
                        initialCenter: _userGpsLocation!,
                        initialZoom: 16,
                        minZoom: 14,
                        maxZoom: 18,
                        onTap: (tapPos, latLng) => _onMapTap(latLng),
                      ),
                      children: [
                        TileLayer(
                          urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                          userAgentPackageName: 'com.example.test1',
                        ),
                        // 300 metru vizuālais aplis
                        CircleLayer(
                          circles: [
                            CircleMarker(
                              point: _userGpsLocation!,
                              radius: 300,
                              useRadiusInMeter: true,
                              color: Colors.blue.withValues(alpha: 0.18),
                              borderColor: Colors.blueAccent,
                              borderStrokeWidth: 2.0,
                            ),
                          ],
                        ),
                        MarkerLayer(
                          markers: [
                            // Lietotāja GPS vietas marķieris
                            Marker(
                              point: _userGpsLocation!,
                              width: 24,
                              height: 24,
                              child: const Icon(
                                Icons.my_location,
                                color: Colors.blueAccent,
                                size: 20,
                              ),
                            ),
                            // Izvēlētais notikuma marķieris
                            if (_selectedPoint != null)
                              Marker(
                                point: _selectedPoint!,
                                width: 40,
                                height: 40,
                                child: const Icon(
                                  Icons.location_on,
                                  color: Colors.redAccent,
                                  size: 38,
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
            ),
          ),
          const SizedBox(height: 12),

          // Adreses teksta lauks
          TextFormField(
            controller: _addressController,
            style: const TextStyle(color: Colors.white),
            decoration: InputDecoration(
              labelText: 'Adrese',
              labelStyle: const TextStyle(color: Colors.white70),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              prefixIcon: const Icon(Icons.place, color: Colors.redAccent),
              suffixIcon: _isGeocoding
                  ? const Padding(
                      padding: EdgeInsets.all(12),
                      child: SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    )
                  : IconButton(
                      icon: const Icon(Icons.refresh, color: Colors.white70),
                      onPressed: () {
                        if (_selectedPoint != null) _reverseGeocode(_selectedPoint!);
                      },
                    ),
            ),
          ),

          const SizedBox(height: 8),

          // Attāluma informācija
          Row(
            children: [
              const Icon(Icons.straighten, size: 16, color: Colors.white54),
              const SizedBox(width: 6),
              Text(
                'Attālums no GPS: ${_distanceFromGps.round()} m (Maks. 300 m)',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: _distanceFromGps > 290 ? Colors.amber : Colors.greenAccent,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final eventType = selectedEventType;
    final selectedName = eventType == null
        ? ''
        : (eventType.name.isEmpty ? eventType.code : eventType.name);

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(12, 12, 12, 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        IconButton(
                          onPressed: () {
                            if (context.canPop()) {
                              context.pop();
                            } else {
                              context.go('/');
                            }
                          },
                          icon: const Icon(Icons.arrow_back),
                        ),
                        Text(
                          eventType == null ? 'Jauns brīdinājums' : 'Ziņo par notikumu',
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),

                    if (eventType == null) ...[
                      const Text(
                        'Izvēlies notikuma veidu',
                        style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 8),
                      LayoutBuilder(
                        builder: (context, constraints) =>
                            _buildEventTypeChoices(constraints.maxWidth),
                      ),
                    ] else ...[
                      const Text(
                        'Norādi notikuma veidu un pievieno detaļas',
                        style: TextStyle(color: Colors.white70, fontSize: 16),
                      ),
                      const SizedBox(height: 16),
                      ReportCategoryWidget(
                        icon: eventType.iconData,
                        teksts: selectedName,
                        description: eventType.description,
                        color: eventType.displayColor,
                        selected: true,
                        horizontal: true,
                        trailing: SizedBox(
                          width: 120,
                          child: OutlinedButton.icon(
                            onPressed: _chooseEventType,
                            icon: const Icon(
                              Icons.swap_horiz,
                              color: Colors.redAccent,
                            ),
                            label: const Text(
                              'Mainīt\nnotikumu',
                              textAlign: TextAlign.center,
                            ),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: Colors.white,
                              side: const BorderSide(
                                color: Colors.redAccent,
                                width: 2,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(18),
                              ),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 12,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],

                    const SizedBox(height: 20),

                    // Lokācijas un kartes komponente
                    _buildLocationPicker(),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 16),
              child: SizedBox(
                width: double.infinity,
                height: 56,
                child: ElevatedButton.icon(
                  onPressed: _sending ? null : _sendReport,
                  icon: _sending
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.send_rounded),
                  label: Text(
                    _sending ? 'Nosūta...' : 'Nosūtīt brīdinājumu',
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.redAccent,
                    foregroundColor: Colors.white,
                    disabledBackgroundColor: Colors.blueGrey,
                    textStyle: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: const AppNavigationBar(selectedIndex: 2),
    );
  }
}
