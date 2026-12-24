import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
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
    addressRequest++;
    searchRequest++;
    setState(() {
      liveResults = [];
      searchingPlaces = false;
      searchError = null;
      resolvingAddress = false;
      if (editingPickup) pickupPoint = null;
    });
  }

  Future<String> _addressFor(LatLng point) async {
    try {
      final uri = Uri.https('nominatim.openstreetmap.org', '/reverse', {
        'lat': point.latitude.toString(),
        'lon': point.longitude.toString(),
        'format': 'jsonv2',
        'zoom': '18',
        'accept-language': 'ar,en',
      });
      final response = await http.get(uri, headers: const {
        'User-Agent': 'YallaGo/1.0',
        'Accept-Language': 'ar',
      }).timeout(const Duration(seconds: 12));
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String,dynamic>;
        final address = data['address'] as Map<String,dynamic>? ?? {};
        final parts = <String>{
          for (final key in ['road','neighbourhood','suburb','village','town','city','state'])
            if (address[key] != null && address[key].toString().isNotEmpty) address[key].toString(),
        };
        if (parts.isNotEmpty) return parts.take(4).join('، ');
        final display = data['display_name']?.toString();
        if (display != null && display.isNotEmpty) return display;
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
    if (!mounted || query.trim().length < 2 || searchingPlaces) return;
    final request = ++searchRequest;
    setState(() { searchingPlaces = true; searchError = null; });
    try {
      final uri = Uri.https('nominatim.openstreetmap.org', '/search', {
        'q': query,
        'format': 'jsonv2',
        'addressdetails': '1',
        'namedetails': '1',
        'limit': '20',
        'countrycodes': 'eg',
        'accept-language': 'ar,en',
        if (pickupPoint != null)
          'viewbox': '${pickupPoint!.longitude - .25},${pickupPoint!.latitude + .25},${pickupPoint!.longitude + .25},${pickupPoint!.latitude - .25}',
      });
      final response = await http.get(
        uri,
        headers: const {
          'User-Agent': 'YallaGo/1.0',
          'Accept-Language': 'ar',
        },
      ).timeout(const Duration(seconds: 12));
      if (response.statusCode != 200) {
        throw Exception('place search failed');
      }
      final data = jsonDecode(response.body) as List<dynamic>;
      final found = data.map((item) {
        final map = item as Map<String, dynamic>;
        final names = map['namedetails'] as Map<String, dynamic>?;
        final shortName = (names?['name:ar'] ??
                names?['name'] ??
                map['name'] ??
                map['display_name'] ??
                query)
            .toString();
        final displayName = (map['display_name'] ?? shortName).toString();
        return _PlaceResult(
          name: shortName,
          subtitle: displayName == shortName ? null : displayName,
          latitude: double.tryParse((map['lat'] ?? '').toString()),
          longitude: double.tryParse((map['lon'] ?? '').toString()),
        );
      }).where((item) => item.latitude != null && item.longitude != null).toList();
      if (!mounted || request != searchRequest || activeController.text.trim() != query) return;
      setState(() => liveResults = found);
    } catch (_) {
      if (!mounted || request != searchRequest) return;
      setState(() { liveResults = []; searchError = 'تعذر البحث، حاول مرة أخرى أو حدد المكان على الخريطة'; });
    } finally {
      if (mounted && request == searchRequest) setState(() => searchingPlaces = false);
    }
  }

  @override
  void initState() {
    super.initState();
    final initial = widget.initialPosition;
    if (initial != null) {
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
    addressRequest++;
    searchRequest++;
    pickupController.dispose();
    destinationController.dispose();
    super.dispose();
  }

  Future<void> useCurrentLocation() async {
    if (locating) return;
    setState(() => locating = true);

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

      const settings = LocationSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 0,
        timeLimit: Duration(seconds: 25),
      );
      final position = await Geolocator.getCurrentPosition(
        locationSettings: settings,
      );

      if (!mounted) return;
      setState(() {
        currentPosition = position;
        pickupController.text = 'موقعي الحالي';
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
      _showLocationMessage('تعذر تحديد موقعك حالياً. حاول مرة تانية.');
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
    if (place.latitude == null || place.longitude == null) return;
    if (!editingPickup && (pickupPoint == null || resolvingAddress)) {
      _showLocationMessage('حدد نقطة الانطلاق أولاً');
      return;
    }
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
      backgroundColor: const Color(0xFFF6F1E8),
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
                  urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                  userAgentPackageName: 'com.example.yalla_go',
                  maxNativeZoom: 19,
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
                  color: const Color(0xFFFFFBF5),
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
          const Center(child: IgnorePointer(child: Icon(Icons.location_on_rounded, size: 38, color: Color(0xFFB98B52)))),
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
                      onTap: () { searchRequest++; setState(() { editingPickup = true; liveResults = []; searchingPlaces = false; searchError = null; }); },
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
                      const SizedBox(width: 8),
                      FilledButton(onPressed: searchingPlaces ? null : () => _searchPlaces(activeController.text.trim()), child: const Text('بحث')),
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
                                    searchError ?? 'اكتب اسم المكان واضغط بحث، أو حدده على الخريطة',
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
                                      color: const Color(0xFFF1ECE4),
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
            color: active ? const Color(0xFFB98B52) : const Color(0xFF817A70)),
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
