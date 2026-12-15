import 'package:go_router/go_router.dart';
import 'package:flutter/material.dart';
import 'package:quick_message/screens/delivery/capture_photo_screen.dart' show CapturePhotoScreen;
import '../screens/delivery/scan_qr_screen.dart' show ScanQrScreen;
import '../screens/delivery/visit_result_screen.dart' show VisitResultScreen;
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
import '../screens/alerts/alerts_screen.dart';
import '../screens/menu/menu_screen.dart';
import '../screens/help/help_support_screen.dart';
import '../screens/profile/terms_view_screen.dart';
import '../screens/profile/bank_card_screen.dart';
import '../providers/auth_provider.dart';
import '../providers/update_controller.dart';
import '../screens/update/update_screen.dart';
import '../services/analytics_service.dart';

// Para acceder al BuildContext desde el router
final GlobalKey<NavigatorState> _rootNavigatorKey = GlobalKey<NavigatorState>();

GoRouter createAppRouter(AuthProvider authProvider, UpdateController updates) {
  return GoRouter(
    navigatorKey: _rootNavigatorKey,
    initialLocation: '/',
    refreshListenable: Listenable.merge([authProvider, updates]),
    observers: [AnalyticsService.instance.observer],
    redirect: (BuildContext context, GoRouterState state) {
      final isAuthenticated = authProvider.isAuthenticated;
      final currentPath = state.matchedLocation;

      // Actualización obligatoria (major/minor): nada más se puede usar, ni el
      // login. Se espera a que termine de guardarse una visita (protect()).
      if (updates.mustBlock) {
        return currentPath == '/actualizar' ? null : '/actualizar';
      }
      if (currentPath == '/actualizar' && !updates.hasUpdate) {
        return isAuthenticated ? '/home' : '/login';
      }

      if (currentPath == '/') {
        return isAuthenticated ? '/home' : '/login';
      }

      // No redirigir
      return null;
    },
    routes: [
      GoRoute(path: '/login', name: 'login', builder: (context, state) => const LoginScreen()),
      GoRoute(path: '/actualizar', name: 'update', builder: (context, state) => const UpdateScreen()),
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
        // Requiere el token del paso 2; sin él se regresa al inicio del flujo.
        redirect: (context, state) => state.extra is ForgotPasswordStep3Args ? null : '/forgot-password-step1',
        builder: (context, state) {
          final args = state.extra as ForgotPasswordStep3Args;
          return ForgotPasswordStep3Screen(email: args.email, resetToken: args.resetToken);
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
      GoRoute(path: '/scan-qr', name: 'scan-qr', builder: (context, state) => const ScanQrScreen()),
      GoRoute(path: '/capture-photo', name: 'capture-photo', builder: (context, state) => const CapturePhotoScreen()),
      GoRoute(path: '/visit-result', name: 'visit-result', builder: (context, state) => const VisitResultScreen()),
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
      GoRoute(path: '/alerts', name: 'alerts', builder: (context, state) => const AlertsScreen()),
      GoRoute(path: '/menu', name: 'menu', builder: (context, state) => const MenuScreen()),
      GoRoute(path: '/help-support', name: 'help-support', builder: (context, state) => const HelpSupportScreen()),
      GoRoute(path: '/terms', name: 'terms', builder: (context, state) => const TermsViewScreen()),
      GoRoute(path: '/bank-card', name: 'bank-card', builder: (context, state) => const BankCardScreen()),
    ],
  );
}
