import 'package:flutter/material.dart';

import '../../../../core/session/rider_session.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/yalla_go_logo.dart';
import 'package:geolocator/geolocator.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../../location/presentation/pages/destination_page.dart';
import '../../../history/presentation/pages/trip_history_page.dart';
import '../../../profile/presentation/pages/profile_page.dart';
import '../../../support/presentation/pages/support_page.dart';
import '../../../notifications/presentation/pages/notifications_page.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final MapController mapController = MapController();
  bool mapReady = false;
  bool locating = false;
  Position? currentPosition;
  String locationText = 'جاري تحديد موقعك...';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _detectLocation());
  }

  Future<void> _detectLocation() async {
    if (!mounted || locating) return;
    setState(() {
      locating = true;
      currentPosition = null;
      locationText = 'جاري تحديد موقعك...';
    });

    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        if (!mounted) return;
        setState(() {
          locating = false;
          locationText = 'فعّل GPS لتحديد موقعك';
        });
        _showMessage('فعّل خدمة الموقع GPS ثم اضغط زر تحديد الموقع.');
        return;
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }

      if (permission == LocationPermission.denied) {
        if (!mounted) return;
        setState(() {
          locating = false;
          locationText = 'لم يتم السماح بالموقع';
        });
        _showMessage('اسمح بالوصول للموقع علشان Yalla Go يحدد نقطة الانطلاق.');
        return;
      }

      if (permission == LocationPermission.deniedForever) {
        if (!mounted) return;
        setState(() {
          locating = false;
          locationText = 'صلاحية الموقع موقوفة';
        });
        _showMessage('فعّل صلاحية الموقع من إعدادات التطبيق ثم حاول مرة تانية.');
        return;
      }

      const settings = LocationSettings(
        accuracy: LocationAccuracy.best,
        distanceFilter: 0,
        timeLimit: Duration(seconds: 25),
      );
      final position = await Geolocator.getCurrentPosition(
        locationSettings: settings,
      );

      if (!mounted) return;
      if (position.accuracy > 150 || DateTime.now().difference(position.timestamp).abs() > const Duration(minutes: 2)) {
        throw StateError('Location fix is not accurate or fresh');
      }
      debugPrint('Yalla Go GPS: ${position.latitude}, ${position.longitude}; accuracy=${position.accuracy}m');
      setState(() {
        currentPosition = position;
        locating = false;
        locationText = 'موقعك الحالي';
      });
      _moveToCurrentLocation();
    } catch (_) {
      if (!mounted) return;
      setState(() {
        locating = false;
        locationText = 'تعذر تحديد الموقع';
      });
      _showMessage('تعذر تحديد موقعك حالياً. حاول مرة تانية.');
    }
  }

  void _moveToCurrentLocation() {
    final position = currentPosition;
    if (!mapReady || position == null) return;
    mapController.move(
      LatLng(position.latitude, position.longitude),
      16.5,
    );
  }

  void _showMessage(String message) {
    if (!mounted) return;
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      drawer: Drawer(
        width: 310,
        backgroundColor: Colors.white,
        child: SafeArea(child: Column(children: [
          Container(margin: const EdgeInsets.all(16), width: double.infinity, padding: const EdgeInsets.all(20),
            decoration: const BoxDecoration(color: AppColors.navy, borderRadius: BorderRadius.all(Radius.circular(22))),
            child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
              const Row(children: [YallaGoLogo(size: 38, darkBackground: true), Spacer(), CircleAvatar(radius: 24, backgroundColor: AppColors.turquoise, child: Icon(Icons.person_rounded, color: Colors.white))]),
              const SizedBox(height: 20),
              Text(RiderSession.name ?? 'مستخدم Yalla Go', textDirection: TextDirection.rtl, style: const TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w800)),
              Text(RiderSession.phone ?? '', style: const TextStyle(color: Colors.white70, fontSize: 13)),
            ])),
          Expanded(child: ListView(padding: const EdgeInsets.all(14), children: [
            _DrawerItem(icon: Icons.history_rounded, label: 'رحلاتي', page: TripHistoryPage()),
            _DrawerItem(icon: Icons.person_outline_rounded, label: 'حسابي', page: ProfilePage()),
            _DrawerItem(icon: Icons.notifications_none_rounded, label: 'الإشعارات', page: NotificationsPage()),
            _DrawerItem(icon: Icons.support_agent_rounded, label: 'المساعدة والدعم', page: SupportPage()),
          ])),
          const Padding(padding: EdgeInsets.all(20), child: Text('Yalla Go', style: TextStyle(color: Colors.grey, fontSize: 12))),
        ])),
      ),
      backgroundColor: AppColors.background,
      body: Column(
        children: [
          Expanded(
            child: Stack(
              children: [
                Positioned.fill(
                  child: FlutterMap(
                    mapController: mapController,
                    options: MapOptions(
                      initialCenter: const LatLng(26.8, 30.8),
                      initialZoom: 6,
                      minZoom: 4,
                      maxZoom: 19,
                      onMapReady: () {
                        mapReady = true;
                        _moveToCurrentLocation();
                      },
                    ),
                    children: [
                      TileLayer(
                        urlTemplate:
                            'https://maps.geoapify.com/v1/tile/osm-bright/{z}/{x}/{y}.png?apiKey=a8769512c31849feb34e29d5083b7ce9',
                        userAgentPackageName: 'com.example.yalla_go',
                        maxNativeZoom: 20,
                      ),
                      if (currentPosition != null)
                        MarkerLayer(
                          markers: [
                            Marker(
                              point: LatLng(
                                currentPosition!.latitude,
                                currentPosition!.longitude,
                              ),
                              width: 54,
                              height: 54,
                              child: const _UserMapMarker(),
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
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                    child: Row(
                      children: [
                        Builder(
                          builder: (menuContext) => _MapButton(
                            icon: Icons.menu_rounded,
                            onTap: () =>
                                Scaffold.of(menuContext).openDrawer(),
                          ),
                        ),
                        const Spacer(),
                        const YallaGoLogo(size: 42, showName: false),
                        const Spacer(),
                        _MapButton(
                          icon: Icons.notifications_none_rounded,
                          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => NotificationsPage())),
                        ),
                      ],
                    ),
                  ),
                ),
                Positioned(
                  left: 16,
                  bottom: 16,
                  child: _LocationStatus(locating: locating, label: locationText),
                ),
                Positioned(
                  right: 16,
                  bottom: 16,
                  child: _MapButton(
                    icon: locating
                        ? Icons.hourglass_top_rounded
                        : Icons.near_me_rounded,
                    onTap: () async {
                      await _detectLocation();
                    },
                  ),
                ),
              ],
            ),
          ),
          SafeArea(
            top: false,
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 22),
              decoration: const BoxDecoration(
                color: Color(0xFFFFFCF7),
                borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
                boxShadow: [
                  BoxShadow(
                    color: Color(0x22000000),
                    blurRadius: 28,
                    offset: Offset(0, -8),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 38,
                      height: 4,
                      decoration: BoxDecoration(
                        color: AppColors.turquoise,
                        borderRadius: BorderRadius.circular(20),
                      ),
                    ),
                  ),
                  const SizedBox(height: 17),
                  Text(
                    'أهلاً بيك، ${RiderSession.name ?? 'صاحبنا'}',
                    textDirection: TextDirection.rtl,
                    textAlign: TextAlign.right,
                    style: TextStyle(
                      color: Color(0xFF171817),
                      fontSize: 17,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 5),
                  const Text(
                    'مشوارك يبدأ منين النهارده؟',
                    textDirection: TextDirection.rtl,
                    textAlign: TextAlign.right,
                    style: TextStyle(
                      color: Color(0xFF6E675E),
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 15),
                  Material(
                    color: AppColors.surfaceSoft,
                    borderRadius: BorderRadius.circular(16),
                    child: InkWell(
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => DestinationPage(initialPosition: currentPosition),
                        ),
                      ),
                      borderRadius: BorderRadius.circular(16),
                      child: const SizedBox(
                        height: 55,
                        child: Row(
                          textDirection: TextDirection.rtl,
                          children: [
                            SizedBox(width: 16),
                            Icon(
                              Icons.search_rounded,
                              color: Color(0xFF171817),
                              size: 22,
                            ),
                            SizedBox(width: 11),
                            Expanded(
                              child: Text(
                                'ابحث عن مكان أو اختر من الخريطة',
                                textDirection: TextDirection.rtl,
                                style: TextStyle(
                                  color: Color(0xFF777168),
                                  fontSize: 12,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(children: [
                    for (final item in [('car.jpg', 'عربية'), ('motorcycle.jpg', 'موتوسيكل')])
                      Expanded(child: InkWell(onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => DestinationPage(initialPosition: currentPosition))), child: Column(children: [Image.asset('assets/images/${item.$1}', height: 66, width: 100, fit: BoxFit.contain), Text(item.$2, style: const TextStyle(fontSize: 12, color: AppColors.navy, fontWeight: FontWeight.w700))]))),
                  ]),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MapButton extends StatelessWidget {
  const _MapButton({required this.icon, required this.onTap});
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.white,
      shape: const CircleBorder(),
      elevation: 3,
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: SizedBox(
          width: 46,
          height: 46,
          child: Icon(icon, color: AppColors.navy, size: 22),
        ),
      ),
    );
  }
}

class _LocationStatus extends StatelessWidget {
  const _LocationStatus({
    required this.locating,
    required this.label,
  });

  final bool locating;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(18),
        boxShadow: const [
          BoxShadow(color: Color(0x22000000), blurRadius: 8),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        textDirection: TextDirection.rtl,
        children: [
          if (locating)
            const SizedBox(
              width: 14,
              height: 14,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: Color(0xFF2D8CFF),
              ),
            )
          else
            const Icon(Icons.my_location_rounded,
                size: 15, color: Color(0xFF2D8CFF)),
          const SizedBox(width: 6),
          Text(
            label,
            textDirection: TextDirection.rtl,
            style: const TextStyle(
              color: Color(0xFF171817),
              fontSize: 10,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _UserMapMarker extends StatelessWidget {
  const _UserMapMarker();

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.turquoise.withOpacity(.16),
        shape: BoxShape.circle,
      ),
      alignment: Alignment.center,
      child: Container(
        width: 22,
        height: 22,
        decoration: BoxDecoration(
          color: AppColors.turquoise,
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white, width: 4),
          boxShadow: const [
            BoxShadow(color: Color(0x44000000), blurRadius: 8),
          ],
        ),
      ),
    );
  }
}

class _QuickPlace extends StatelessWidget {
  const _QuickPlace({required this.icon, required this.label});
  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.surfaceSoft,
        borderRadius: BorderRadius.circular(22),
      ),
      child: Row(
        textDirection: TextDirection.rtl,
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: AppColors.navy),
          const SizedBox(width: 6),
          Text(
            label,
            textDirection: TextDirection.rtl,
            style: const TextStyle(
              color: Color(0xFF292A27),
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _DrawerItem extends StatelessWidget {
  const _DrawerItem({required this.icon, required this.label, this.page});
  final IconData icon;
  final String label;
  final Widget? page;
  @override
  Widget build(BuildContext context) => ListTile(
    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    trailing: Container(width: 42, height: 42, decoration: BoxDecoration(color: const Color(0xFFEAF7F8), borderRadius: BorderRadius.circular(13)), child: Icon(icon, color: AppColors.navy, size: 21)),
    leading: const Icon(Icons.chevron_left_rounded, color: Color(0xFF817A70)),
    title: Text(label, textDirection: TextDirection.rtl, textAlign: TextAlign.right,
      style: const TextStyle(color: Color(0xFF171817), fontWeight: FontWeight.w700)),
    onTap: () {
      Navigator.pop(context);
      if (page != null) Navigator.push(context, MaterialPageRoute(builder: (_) => page!));
    },
  );
}
