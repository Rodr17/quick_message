import 'package:go_router/go_router.dart';
import 'package:flutter/material.dart';
import '../screens/login_screen.dart';
import '../screens/auth/register/register_flow_screen.dart';
import '../screens/auth/forgot_password/forgot_password_step1_screen.dart';
import '../screens/auth/forgot_password/forgot_password_step2_screen.dart';
import '../screens/auth/forgot_password/forgot_password_step3_screen.dart';
import '../screens/home/home_screen.dart';
import '../screens/map/map_screen.dart';
import '../screens/delivery/active_delivery_screen.dart';
import '../screens/delivery/delivery_completion_screen.dart';
import '../screens/delivery/delivery_details_screen.dart';
import '../screens/profile/profile_screen.dart';
import '../screens/payments/payment_history_screen.dart';
import '../screens/debtor/debtor_screen.dart';
import '../screens/alerts/alerts_screen.dart';
import '../screens/menu/menu_screen.dart';
import '../screens/help/help_support_screen.dart';
import '../providers/auth_provider.dart';

// Para acceder al BuildContext desde el router
final GlobalKey<NavigatorState> _rootNavigatorKey = GlobalKey<NavigatorState>();

GoRouter createAppRouter(AuthProvider authProvider) {
  return GoRouter(
    navigatorKey: _rootNavigatorKey,
    initialLocation: '/',
    refreshListenable: authProvider,
    redirect: (BuildContext context, GoRouterState state) {
      final isAuthenticated = authProvider.isAuthenticated;
      final currentPath = state.matchedLocation;

      if (currentPath == '/') {
        return isAuthenticated ? '/home' : '/login';
      }

      // No redirigir
      return null;
    },
    routes: [
      GoRoute(path: '/login', name: 'login', builder: (context, state) => const LoginScreen()),
      GoRoute(path: '/register', name: 'register', builder: (context, state) => const RegisterFlowScreen()),
      GoRoute(
        path: '/forgot-password-step1',
        name: 'forgot-password-step1',
        builder: (context, state) => const ForgotPasswordStep1Screen(),
      ),
      GoRoute(
        path: '/forgot-password-step2',
        name: 'forgot-password-step2',
        builder: (context, state) {
          final email = state.extra as String? ?? '';
          return ForgotPasswordStep2Screen(email: email);
        },
      ),
      GoRoute(
        path: '/forgot-password-step3',
        name: 'forgot-password-step3',
        builder: (context, state) {
          final email = state.extra as String? ?? '';
          return ForgotPasswordStep3Screen(email: email);
        },
      ),
      GoRoute(path: '/home', name: 'home', builder: (context, state) => const HomeScreen()),
      GoRoute(path: '/map', name: 'map', builder: (context, state) => const MapScreen()),
      GoRoute(
        path: '/delivery/:id',
        name: 'delivery-details',
        builder: (context, state) {
          final deliveryId = state.pathParameters['id']!;
          return DeliveryDetailsScreen(deliveryId: deliveryId);
        },
      ),
      GoRoute(
        path: '/delivery/:id/active',
        name: 'active-delivery',
        builder: (context, state) {
          final deliveryId = state.pathParameters['id']!;
          return ActiveDeliveryScreen(deliveryId: deliveryId);
        },
      ),
      GoRoute(
        path: '/delivery/:id/complete',
        name: 'complete-delivery',
        builder: (context, state) {
          final deliveryId = state.pathParameters['id']!;
          return DeliveryCompletionScreen(deliveryId: deliveryId);
        },
      ),
      GoRoute(path: '/profile', name: 'profile', builder: (context, state) => const ProfileScreen()),
      GoRoute(
        path: '/payments-history',
        name: 'payments-history',
        builder: (context, state) => const PaymentHistoryScreen(),
      ),
      GoRoute(path: '/debtor', name: 'debtor', builder: (context, state) => const DebtorScreen()),
      GoRoute(path: '/alerts', name: 'alerts', builder: (context, state) => const AlertsScreen()),
      GoRoute(path: '/menu', name: 'menu', builder: (context, state) => const MenuScreen()),
      GoRoute(path: '/help-support', name: 'help-support', builder: (context, state) => const HelpSupportScreen()),
    ],
  );
}
