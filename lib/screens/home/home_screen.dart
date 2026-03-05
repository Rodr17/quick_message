import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import '../../config/app_colors.dart';
import '../../config/app_text_styles.dart';
import '../../config/app_spacing.dart';
import '../../widgets/custom_nav_icons.dart';
import '../map/map_screen.dart';
import '../menu/menu_screen.dart';
import '../profile/profile_screen.dart';
import '../alerts/alerts_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _currentIndex = 0;

  final List<Widget> _screens = const [MapScreen(), MenuScreen(), ProfileScreen(), AlertsScreen()];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: _screens[_currentIndex],
      bottomNavigationBar: Container(
        height: AppSpacing.bottomNavHeight,
        decoration: BoxDecoration(
          color: AppColors.backgroundWhite,
          boxShadow: [
            BoxShadow(color: Colors.black.withValues(alpha: 0.08), blurRadius: 8, offset: const Offset(0, -2)),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Divider con degradado azul
            Container(
              height: 2.h,
              decoration: const BoxDecoration(
                gradient: LinearGradient(colors: [Color(0xFF99E7FF), AppColors.accentBlue, Color(0xFF0779BE)]),
              ),
            ),

            // Navigation bar personalizado
            Expanded(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _buildNavItem(
                    index: 0,
                    iconBuilder: (color, size) => CustomNavIcons.mapPin(color: color, size: size),
                    label: 'Mapa',
                  ),
                  _buildNavItem(
                    index: 1,
                    iconBuilder: (color, size) => CustomNavIcons.groups(color: color, size: size),
                    label: 'Deudor',
                  ),
                  _buildNavItem(
                    index: 2,
                    iconBuilder: (color, size) => CustomNavIcons.person(color: color, size: size),
                    label: 'Perfil',
                  ),
                  _buildNavItem(
                    index: 3,
                    iconBuilder: (color, size) => CustomNavIcons.notifications(color: color, size: size),
                    label: 'Alertas',
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNavItem({
    required int index,
    required Widget Function(Color color, double size) iconBuilder,
    required String label,
  }) {
    final isSelected = _currentIndex == index;

    return GestureDetector(
      onTap: () {
        setState(() => _currentIndex = index);
      },
      child: Container(
        color: Colors.transparent,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            InkWell(
              child: Container(
                width: 55.w,
                height: 55.h,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  gradient: isSelected
                      ? LinearGradient(
                          colors: [AppColors.accentBlue, Color(0xFF0779BE)],
                          begin: Alignment(-0.00, 0.50),
                          end: Alignment(1.00, 0.50),
                        )
                      : null,
                  shape: BoxShape.circle,
                ),
                child: isSelected
                    ? Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          iconBuilder(Colors.white, 20.sp),
                          Text(
                            label,
                            style: AppTextStyles.bodySmall.copyWith(
                              fontSize: 10.sp,
                              color: Colors.white,
                              height: 1.6.h,
                            ),
                          ),
                        ],
                      )
                    : Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          iconBuilder(const Color(0xFF6D6E71), 20.sp),
                          Text(
                            label,
                            style: AppTextStyles.bodySmall.copyWith(
                              fontSize: 10.sp,
                              color: const Color(0xFF6D6E71),
                              height: 1.6.h,
                            ),
                          ),
                        ],
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
