import 'package:flutter/material.dart';
import '../../../../core/session/rider_session.dart';
import '../../../../core/routes/app_routes.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/yalla_go_logo.dart';

class OnboardingPage extends StatefulWidget {
  const OnboardingPage({super.key});

  @override
  State<OnboardingPage> createState() => _OnboardingPageState();
}

class _OnboardingPageState extends State<OnboardingPage> {
  final _controller = PageController();
  int _index = 0;

  static const _pages = [
    (
      icon: Icons.route_rounded,
      accentIcon: Icons.my_location_rounded,
      title: 'مشوارك.. بطريقتك',
      description: 'حدد وجهتك وشوف السعر الاسترشادي قبل ما تطلب رحلتك.',
    ),
    (
      icon: Icons.local_offer_rounded,
      accentIcon: Icons.two_wheeler_rounded,
      title: 'اختار العرض المناسب',
      description: 'استقبل عروض الكباتن القريبين وقارن السعر ووقت الوصول براحتك.',
    ),
    (
      icon: Icons.verified_user_rounded,
      accentIcon: Icons.shield_rounded,
      title: 'رحلة أوضح من البداية',
      description: 'بيانات الكابتن والرحلة قدامك، من أول الطلب لحد ما توصل.',
    ),
  ];

  Future<void> _finish() async {
    await RiderSession.markOnboardingSeen();
    if (mounted) Navigator.pushReplacementNamed(context, AppRoutes.welcome);
  }

  void _next() {
    if (_index == _pages.length - 1) {
      _finish();
      return;
    }
    _controller.nextPage(
      duration: const Duration(milliseconds: 380),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 14, 22, 0),
              child: Row(
                children: [
                  const YallaGoLogo(size: 38),
                  const Spacer(),
                  TextButton(
                    onPressed: _finish,
                    child: const Text(
                      'تخطي',
                      textDirection: TextDirection.rtl,
                      style: TextStyle(color: AppColors.textMutedDark),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: PageView.builder(
                controller: _controller,
                itemCount: _pages.length,
                onPageChanged: (value) => setState(() => _index = value),
                itemBuilder: (context, index) {
                  final page = _pages[index];
                  return Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 26),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Flexible(
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(24),
                            child: Image.asset('assets/images/onboarding_${index + 1}.jpg',
                              width: double.infinity, fit: BoxFit.contain,
                              errorBuilder: (_, __, ___) => Icon(page.icon, size: 100, color: AppColors.turquoise)),
                          ),
                        ),
                        const SizedBox(height: 24),
                        Text(
                          page.title,
                          textAlign: TextAlign.center,
                          textDirection: TextDirection.rtl,
                          style: const TextStyle(
                            color: AppColors.textDark,
                            fontSize: 29,
                            height: 1.25,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 14),
                        Text(
                          page.description,
                          textAlign: TextAlign.center,
                          textDirection: TextDirection.rtl,
                          style: const TextStyle(
                            color: AppColors.textMutedDark,
                            fontSize: 16,
                            height: 1.7,
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 28),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(
                      _pages.length,
                      (i) => AnimatedContainer(
                        duration: const Duration(milliseconds: 250),
                        width: i == _index ? 28 : 7,
                        height: 7,
                        margin: const EdgeInsets.symmetric(horizontal: 4),
                        decoration: BoxDecoration(
                          color: i == _index
                              ? AppColors.turquoise
                              : AppColors.surfaceSoft,
                          borderRadius: BorderRadius.circular(20),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  SizedBox(
                    width: double.infinity,
                    height: 58,
                    child: FilledButton(
                      onPressed: _next,
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.white,
                        foregroundColor: AppColors.textDark,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(18),
                        ),
                      ),
                      child: Text(
                        _index == _pages.length - 1 ? 'ابدأ الآن' : 'التالي',
                        textDirection: TextDirection.rtl,
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
