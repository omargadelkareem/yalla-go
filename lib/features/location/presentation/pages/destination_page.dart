import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import '../../../../core/location/fresh_location.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:http/http.dart' as http;

import '../../../ride/presentation/pages/ride_options_page.dart';

class DestinationPage extends StatefulWidget {
  const DestinationPage({super.key, this.initialPosition});
  final Position? initialPosition;

  @override
  State<DestinationPage> createState() => _DestinationPageState();
}

class _DestinationPageState extends State<DestinationPage> {
  final MapController mapController = MapController();
  bool mapReady = false;
  LatLng mapCenter = const LatLng(26.8, 30.8);
  LatLng? pickupPoint;
  final pickupController = TextEditingController();
  final destinationController = TextEditingController();
  bool editingPickup = false;
  bool locating = false;
  Position? currentPosition;
  static const apiKey = String.fromEnvironment('GEOAPIFY_API_KEY', defaultValue: 'a8769512c31849feb34e29d5083b7ce9');
  Timer? searchDebounce;
  int addressRequest = 0;
  int searchRequest = 0;
  bool resolvingAddress = false;
  String? searchError;
  bool searchingPlaces = false;
  List<_PlaceResult> liveResults = [];



  TextEditingController get activeController =>
      editingPickup ? pickupController : destinationController;

  List<_PlaceResult> get results {
    final query = activeController.text.trim();
    if (query.isEmpty) {
      return [];
    }
    return liveResults;
  }

  void onSearchChanged(String value) {
    searchDebounce?.cancel();
    if (editingPickup) addressRequest++;
    searchRequest++;
    setState(() {
      liveResults = [];
      searchingPlaces = value.trim().length >= 2;
      searchError = null;
      if (editingPickup) { resolvingAddress = false; pickupPoint = null; }
    });
    final query = value.trim();
    if (query.length >= 2) {
      searchDebounce = Timer(const Duration(milliseconds: 350), () => _searchPlaces(query));
    }
  }

  Future<String> _addressFor(LatLng point) async {
    try {
      final uri = Uri.https('api.geoapify.com', '/v1/geocode/reverse', {
        'lat': point.latitude.toString(),
        'lon': point.longitude.toString(),
        'lang': 'ar',
        'format': 'json',
        'limit': '5',
        'apiKey': apiKey,
      });
      final response = await http.get(uri).timeout(const Duration(seconds: 12));
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String,dynamic>;
        final results = data['results'] as List<dynamic>? ?? [];
        for (final result in results) {
          final lat = (result['lat'] as num?)?.toDouble();
          final lon = (result['lon'] as num?)?.toDouble();
          if (lat == null || lon == null) continue;
          final distance = Geolocator.distanceBetween(point.latitude, point.longitude, lat, lon);
          if (distance > 500 || result['country_code'] != 'eg') continue;
          final parts = <String>{
            for (final key in ['street', 'suburb', 'city', 'town', 'village', 'state'])
              if (result[key] != null && result[key].toString().trim().isNotEmpty)
                result[key].toString(),
          };
          if (parts.isNotEmpty) return parts.join('، ');
        }
      }
    } catch (_) {}
    return 'نقطة على الخريطة (${point.latitude.toStringAsFixed(5)}, ${point.longitude.toStringAsFixed(5)})';
  }

  Future<void> _resolvePickup(LatLng point) async {
    final request = ++addressRequest;
    setState(() { resolvingAddress = true; pickupController.text = 'جاري تحديد العنوان...'; });
    final name = await _addressFor(point);
    if (!mounted || request != addressRequest) return;
    setState(() { pickupController.text = name; resolvingAddress = false; });
  }

  Future<void> _confirmMapPoint() async {
    if (resolvingAddress || locating) return;
    final point = mapCenter;
    if (editingPickup || pickupPoint == null) {
      setState(() { pickupPoint = point; editingPickup = false; });
      await _resolvePickup(point);
      return;
    }
    final request = ++addressRequest;
    setState(() => resolvingAddress = true);
    final name = await _addressFor(point);
    if (!mounted || request != addressRequest) return;
    setState(() => resolvingAddress = false);
    selectPlace(_PlaceResult(name: name, latitude: point.latitude, longitude: point.longitude));
  }

  Future<void> _searchPlaces(String query) async {
    if (!mounted || query.trim().length < 2) return;
    final request = ++searchRequest;
    setState(() { searchingPlaces = true; searchError = null; });
    try {
      if (apiKey.isEmpty) throw StateError('Missing API key');
      final bias = pickupPoint ?? (currentPosition == null ? null : LatLng(currentPosition!.latitude, currentPosition!.longitude));
      final uri = Uri.https('api.geoapify.com', '/v1/geocode/autocomplete', {
        'text': query,
        'format': 'json',
        'lang': 'ar',
        'limit': '10',
        'filter': 'countrycode:eg',
        if (bias != null) 'bias': 'proximity:${bias.longitude},${bias.latitude}',
        'apiKey': apiKey,
      });
      final response = await http.get(uri).timeout(const Duration(seconds: 12));
      if (response.statusCode != 200) throw Exception('place search failed');
      final data = jsonDecode(response.body) as Map<String,dynamic>;
      final found = (data['results'] as List<dynamic>? ?? []).map((item) {
        final map = item as Map<String,dynamic>;
        final name = (map['name'] ?? map['address_line1'] ?? map['formatted'] ?? query).toString();
        return _PlaceResult(
          name: name,
          subtitle: map['formatted']?.toString(),
          latitude: (map['lat'] as num?)?.toDouble(),
          longitude: (map['lon'] as num?)?.toDouble(),
        );
      }).where((item) => item.latitude != null && item.longitude != null).toList();
      if (!mounted || request != searchRequest || activeController.text.trim() != query) return;
      setState(() => liveResults = found);
    } catch (_) {
      if (!mounted || request != searchRequest) return;
      setState(() { liveResults = []; searchError = apiKey.isEmpty ? 'مفتاح خدمة الخرائط غير مهيأ' : 'تعذر البحث، حاول مرة أخرى أو حدد المكان على الخريطة'; });
    } finally {
      if (mounted && request == searchRequest) setState(() => searchingPlaces = false);
    }
  }

  @override
  void initState() {
    super.initState();
    final initial = widget.initialPosition;
    if (initial != null && FreshLocation.isUsable(initial)) {
      currentPosition = initial;
      pickupPoint = LatLng(initial.latitude, initial.longitude);
      mapCenter = pickupPoint!;
      pickupController.text = 'جاري تحديد العنوان...';
      WidgetsBinding.instance.addPostFrameCallback((_) { if (mounted) _resolvePickup(pickupPoint!); });
    } else {
      WidgetsBinding.instance.addPostFrameCallback((_) => useCurrentLocation());
    }
  }

  @override
  void dispose() {
    searchDebounce?.cancel();
    addressRequest++;
    searchRequest++;
    pickupController.dispose();
    destinationController.dispose();
    super.dispose();
  }

  Future<void> useCurrentLocation() async {
    if (locating) return;
    addressRequest++;
    searchRequest++;
    searchDebounce?.cancel();
    setState(() { locating = true; pickupPoint = null; currentPosition = null; resolvingAddress = false; pickupController.clear(); liveResults = []; searchingPlaces = false; });

    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        if (!mounted) return;
        _showLocationMessage('فعّل خدمة الموقع GPS وحاول مرة تانية.');
        return;
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }

      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        if (!mounted) return;
        _showLocationMessage(
          permission == LocationPermission.deniedForever
              ? 'صلاحية الموقع مرفوضة نهائياً. فعّلها من إعدادات التطبيق.'
              : 'لازم تسمح بالوصول للموقع علشان نحدد نقطة الانطلاق.',
        );
        return;
      }

      final position = await FreshLocation.acquire();

      if (!mounted) return;
      if (position.accuracy > 150 || DateTime.now().difference(position.timestamp).abs() > const Duration(minutes: 2)) {
        throw StateError('Location fix is not accurate or fresh');
      }
      debugPrint('Yalla Go GPS: ${position.latitude}, ${position.longitude}; accuracy=${position.accuracy}m');
      setState(() {
        currentPosition = position;
        pickupController.text = 'جاري تحديد العنوان...';
        editingPickup = false;
        mapCenter = LatLng(position.latitude, position.longitude);
        pickupPoint = mapCenter;
      });
      if (mapReady) {
        mapController.move(mapCenter, 16.5);
      }
      await _resolvePickup(pickupPoint!);
    } catch (_) {
      if (!mounted) return;
      _showLocationMessage('تعذر تحديد موقع دقيق. فعّل الموقع الدقيق وحاول مرة تانية.');
    } finally {
      if (mounted) setState(() => locating = false);
    }
  }

  void _showLocationMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            message,
            textDirection: TextDirection.rtl,
            textAlign: TextAlign.right,
          ),
        ),
      );
  }

  void selectPlace(_PlaceResult place) {
    if (locating || place.latitude == null || place.longitude == null) return;
    if (!editingPickup && (pickupPoint == null || resolvingAddress)) {
      _showLocationMessage('حدد نقطة الانطلاق أولاً');
      return;
    }
    searchDebounce?.cancel();
    addressRequest++;
    searchRequest++;
    setState(() {
      resolvingAddress = false;
      searchingPlaces = false;
      activeController.text = place.name;
      if (place.latitude != null && place.longitude != null) {
        mapCenter = LatLng(place.latitude!, place.longitude!);
      }
      activeController.selection =
          TextSelection.collapsed(offset: activeController.text.length);
    });
    if (mapReady && place.latitude != null && place.longitude != null) {
      mapController.move(mapCenter, 16.5);
    }
    if (editingPickup) {
      setState(() { pickupPoint = mapCenter; editingPickup = false; liveResults = []; });
      return;
    }
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => RideOptionsPage(
          pickup: pickupController.text.trim(),
          destination: destinationController.text.trim(),
          pickupLatitude: pickupPoint?.latitude,
          pickupLongitude: pickupPoint?.longitude,
          destinationLatitude: place.latitude,
          destinationLongitude: place.longitude,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF4F7F9),
      body: Stack(
        children: [
          Positioned.fill(
            child: FlutterMap(
              mapController: mapController,
              options: MapOptions(
                initialCenter: mapCenter,
                initialZoom: pickupPoint == null ? 6 : 16.5,
                minZoom: 4,
                maxZoom: 19,
                onMapReady: () {
                  mapReady = true;
                  if (pickupPoint != null) {
                    mapController.move(mapCenter, 16.5);
                  }
                },
                onPositionChanged: (camera, hasGesture) {
                  if (hasGesture) {
                    mapCenter = camera.center;
                  }
                },
              ),
              children: [
                TileLayer(
                  urlTemplate: 'https://maps.geoapify.com/v1/tile/osm-bright/{z}/{x}/{y}.png?apiKey=a8769512c31849feb34e29d5083b7ce9',
                  userAgentPackageName: 'com.example.yalla_go',
                  maxNativeZoom: 20,
                ),
                if (pickupPoint != null)
                  MarkerLayer(
                    markers: [
                      Marker(
                        point: LatLng(
                          pickupPoint!.latitude,
                          pickupPoint!.longitude,
                        ),
                        width: 44,
                        height: 44,
                        child: const _PickupMarker(),
                      ),
                    ],
                  ),
                RichAttributionWidget(
                  attributions: const [
                    TextSourceAttribution('OpenStreetMap contributors'),
                          TextSourceAttribution('Geoapify'),
                  ],
                ),
              ],
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Align(
                alignment: Alignment.topLeft,
                child: Material(
                  color: Colors.white,
                  shape: const CircleBorder(),
                  elevation: 3,
                  child: IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.arrow_back_rounded,
                        color: Color(0xFF171817)),
                  ),
                ),
              ),
            ),
          ),
          Center(child: IgnorePointer(child: Transform.translate(offset: const Offset(0, -19), child: const Icon(Icons.location_on_rounded, size: 38, color: Color(0xFFB98B52))))),
          Positioned(
            right: 16,
            bottom: 390,
            child: Material(
              color: const Color(0xFFFFFBF5),
              shape: const CircleBorder(),
              elevation: 3,
              child: IconButton(
                onPressed: locating ? null : useCurrentLocation,
                icon: locating
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.3,
                          color: Color(0xFFB98B52),
                        ),
                      )
                    : const Icon(
                        Icons.my_location_rounded,
                        color: Color(0xFF171817),
                      ),
              ),
            ),
          ),
          Align(
            alignment: Alignment.bottomCenter,
            child: Container(
              constraints: const BoxConstraints(maxHeight: 455),
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 18),
              decoration: const BoxDecoration(
                color: Color(0xFFFFFBF5),
                borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
                boxShadow: [
                  BoxShadow(
                    color: Color(0x22000000),
                    blurRadius: 25,
                    offset: Offset(0, -8),
                  ),
                ],
              ),
              child: SafeArea(
                top: false,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 38,
                      height: 4,
                      decoration: BoxDecoration(
                        color: const Color(0xFFD7D0C5),
                        borderRadius: BorderRadius.circular(20),
                      ),
                    ),
                    const SizedBox(height: 14),
                    const Align(
                      alignment: Alignment.centerRight,
                      child: Text(
                        'حدد مشوارك',
                        textDirection: TextDirection.rtl,
                        style: TextStyle(
                          color: Color(0xFF171817),
                          fontSize: 21,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    _LocationField(
                      controller: pickupController,
                      hint: 'من أين؟',
                      icon: Icons.my_location_rounded,
                      active: editingPickup,
                      onTap: () { if (editingPickup) return; searchDebounce?.cancel(); searchRequest++; setState(() { editingPickup = true; liveResults = []; searchingPlaces = false; searchError = null; }); },
                      onChanged: onSearchChanged,
                    ),
                    const SizedBox(height: 9),
                    _LocationField(
                      controller: destinationController,
                      hint: 'إلى أين؟',
                      icon: Icons.location_on_rounded,
                      active: !editingPickup,
                      autofocus: true,
                      onTap: () { searchRequest++; setState(() { editingPickup = false; liveResults = []; searchingPlaces = false; searchError = null; }); },
                      onChanged: onSearchChanged,
                    ),
                    const SizedBox(height: 8),
                    Row(children: [
                      Expanded(child: OutlinedButton(onPressed: resolvingAddress || locating ? null : _confirmMapPoint, child: Text(editingPickup || pickupPoint == null ? 'تأكيد نقطة الانطلاق' : 'تحديد الوجهة من الخريطة'))),

                    ]),
                    const SizedBox(height: 8),
                    Align(
                      alignment: Alignment.centerRight,
                      child: Text(
                        activeController.text.trim().isEmpty
                            ? 'ابحث عن وجهتك'
                            : 'نتائج البحث',
                        textDirection: TextDirection.rtl,
                        style: const TextStyle(
                          color: Color(0xFF817A70),
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(height: 5),
                    Flexible(
                      child: searchingPlaces
                          ? const Center(
                              child: CircularProgressIndicator(
                                strokeWidth: 2.4,
                                color: Color(0xFFB98B52),
                              ),
                            )
                          : results.isEmpty
                              ? Center(
                                  child: Text(
                                    searchError ?? 'اكتب اسم المكان أو حدده على الخريطة',
                                    textDirection: TextDirection.rtl,
                                    style: const TextStyle(color: Color(0xFF817A70)),
                                  ),
                                )
                              : ListView.separated(
                              padding: EdgeInsets.zero,
                              shrinkWrap: true,
                              itemCount: results.length,
                              separatorBuilder: (_, __) => const Divider(
                                height: 1,
                                color: Color(0xFFE7E0D6),
                              ),
                              itemBuilder: (_, index) {
                                final place = results[index];
                                return ListTile(
                                  dense: true,
                                  contentPadding: EdgeInsets.zero,
                                  onTap: () => selectPlace(place),
                                  leading: Container(
                                    width: 38,
                                    height: 38,
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFF1F5F7),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: const Icon(
                                      Icons.location_on_outlined,
                                      color: Color(0xFFB98B52),
                                      size: 19,
                                    ),
                                  ),
                                  title: Text(
                                    place.name,
                                    textDirection: TextDirection.rtl,
                                    textAlign: TextAlign.right,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: Color(0xFF171817),
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  subtitle: place.subtitle == null
                                      ? null
                                      : Text(
                                          place.subtitle!,
                                          textDirection: TextDirection.rtl,
                                          textAlign: TextAlign.right,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            color: Color(0xFF817A70),
                                            fontSize: 10,
                                          ),
                                        ),
                                );
                              },
                            ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _LocationField extends StatelessWidget {
  const _LocationField({
    required this.controller,
    required this.hint,
    required this.icon,
    required this.active,
    required this.onTap,
    required this.onChanged,
    this.autofocus = false,
  });

  final TextEditingController controller;
  final String hint;
  final IconData icon;
  final bool active;
  final VoidCallback onTap;
  final ValueChanged<String> onChanged;
  final bool autofocus;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      autofocus: autofocus,
      onTap: onTap,
      onChanged: onChanged,
      textDirection: TextDirection.rtl,
      textAlign: TextAlign.right,
      cursorColor: const Color(0xFF171817),
      style: const TextStyle(
        color: Color(0xFF171817),
        fontSize: 14,
        fontWeight: FontWeight.w700,
      ),
      decoration: InputDecoration(
        hintText: hint,
        hintTextDirection: TextDirection.rtl,
        hintStyle: const TextStyle(color: Color(0xFF817A70)),
        suffixIcon: Icon(icon,
            color: active ? const Color(0xFF08B8C5) : const Color(0xFF817A70)),
        filled: true,
        fillColor: const Color(0xFFF1ECE4),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(15),
          borderSide: BorderSide(
            color: active ? const Color(0xFFB98B52) : Colors.transparent,
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(15),
          borderSide: const BorderSide(color: Color(0xFFB98B52), width: 1.3),
        ),
      ),
    );
  }
}

class _CenterPin extends StatelessWidget {
  const _CenterPin();

  @override
  Widget build(BuildContext context) {
    return const Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.location_on_rounded, color: Color(0xFFB98B52), size: 48),
        SizedBox(height: 2),
        Text(
          'حرّك الخريطة لتحديد النقطة',
          textDirection: TextDirection.rtl,
          style: TextStyle(
            color: Color(0xFF171817),
            fontSize: 11,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}

class _PickupMarker extends StatelessWidget {
  const _PickupMarker();

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF2D8CFF).withOpacity(.16),
        shape: BoxShape.circle,
      ),
      alignment: Alignment.center,
      child: Container(
        width: 18,
        height: 18,
        decoration: BoxDecoration(
          color: const Color(0xFF2D8CFF),
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white, width: 3),
        ),
      ),
    );
  }
}


class _PlaceResult {
  const _PlaceResult({
    required this.name,
    this.subtitle,
    this.latitude,
    this.longitude,
  });

  final String name;
  final String? subtitle;
  final double? latitude;
  final double? longitude;
}
