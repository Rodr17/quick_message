import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:provider/provider.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';
import 'config/app_env.dart';
import 'config/routes.dart';
import 'config/app_theme.dart';
import 'data/delivery_repository.dart';
import 'data/faq_repository.dart';
import 'data/payment_repository.dart';
import 'data/route_repository.dart';
import 'data/update_repository.dart';
import 'providers/auth_provider.dart';
import 'providers/delivery_provider.dart';
import 'providers/faq_provider.dart';
import 'providers/update_controller.dart';
import 'services/app_updater_service.dart';
import 'services/analytics_service.dart';
import 'utils/firestore_client.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // En release, debugPrint escribiría en el registro del teléfono (logcat)
  // datos de deudores, IDs y estados. Solo se permite en depuración/profile.
  if (kReleaseMode) {
    debugPrint = (String? message, {int? wrapWidth}) {};
  }

  // La app se usa solo en vertical: el diseño (ScreenUtil) escala con las
  // medidas de vertical y en horizontal los textos se desbordan.
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);

  // Inicializar Firebase con timeout corto para no bloquear mucho
  await _initializeFirebaseFast();

  // Inicializar Firestore con el databaseId correcto para este proyecto
  await _initializeFirestore();

  // Inicializar Analytics y Performance
  AnalyticsService.instance.init();

  // Capturar errores con Crashlytics
  await _initializeCrashlytics();

  // Iniciar app
  runApp(const QuickMessage());
}

// Inicialización rápida de Firebase (máximo 3 segundos)
Future<void> _initializeFirebaseFast() async {
  try {
    debugPrint('🔥 Inicializando Firebase...');
    await Firebase.initializeApp().timeout(
      const Duration(seconds: 3),
      onTimeout: () {
        debugPrint('⚠️ Firebase timeout - continuando sin Firebase');
        throw TimeoutException('Firebase timed out');
      },
    );
    debugPrint('✅ Firebase listo');
  } catch (e) {
    final mensaje = e.toString();
    debugPrint('⚠️ Firebase no disponible: ${mensaje.length > 100 ? mensaje.substring(0, 100) : mensaje}');
    // Continuar sin Firebase - los providers lo manejarán
  }
}

Future<void> _initializeFirestore() async {
  try {
    await FirestoreClient.init();
    debugPrint('✅ Firestore listo (entorno=${AppEnv.flavor}, base=${AppEnv.firestoreDatabaseId})');
  } catch (e) {
    debugPrint('⚠️ Firestore init error: $e');
  }
}

// Configurar Crashlytics para capturar errores no manejados
Future<void> _initializeCrashlytics() async {
  try {
    // Errores fatales de Flutter (widgets, rendering, etc.)
    FlutterError.onError = FirebaseCrashlytics.instance.recordFlutterFatalError;

    // Errores asíncronos no capturados por Flutter
    PlatformDispatcher.instance.onError = (error, stack) {
      FirebaseCrashlytics.instance.recordError(error, stack, fatal: true);
      return true;
    };
    debugPrint('🔴 Crashlytics configurado');
  } catch (e) {
    debugPrint('⚠️ Crashlytics no disponible: $e');
  }
}

class QuickMessage extends StatefulWidget {
  const QuickMessage({super.key});

  @override
  State<QuickMessage> createState() => _QuickMessageState();
}

class _QuickMessageState extends State<QuickMessage> {
  late final GoRouter _router;
  bool _isRouterInitialized = false;

  /// Con sesión: reporta la versión instalada (para el panel) y ofrece una vez
  /// por sesión los patch opcionales. Los obligatorios los aplica el router.
  void _watchUpdates(AuthProvider auth, UpdateController updates) {
    void check() {
      final uid = auth.isAuthenticated ? auth.firebaseUser?.uid : null;
      if (uid == null) return;
      updates.reportInstalledVersion(uid);
      // El patch se ofrece al llegar a Inicio: si se abriera desde Login o
      // Splash, su goNamed('home') reemplazaría la pila y cerraría el aviso.
      if (updates.shouldOfferOptional && _router.routerDelegate.currentConfiguration.uri.path == '/home') {
        updates.markOptionalOffered();
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (_router.routerDelegate.currentConfiguration.uri.path == '/home') _router.push('/actualizar');
        });
      }
    }

    auth.addListener(check);
    updates.addListener(check);
    _router.routerDelegate.addListener(check);
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        // Raíz de composición: los repositorios (lib/data/) se crean aquí una
        // sola vez y se inyectan; en pruebas se reemplazan por dobles.
        ChangeNotifierProvider(create: (_) => AuthProvider()),
        ChangeNotifierProvider(
          create: (_) => DeliveryProvider(
            deliveries: DeliveryRepository(),
            routes: RouteRepository(),
            payments: PaymentRepository(),
          ),
        ),
        ChangeNotifierProvider(create: (_) => FaqProvider(repository: FaqRepository())),
        // Actualizaciones sin tienda: escucha config/app_version desde el arranque
        // (también sin sesión) y el router bloquea si es obligatoria.
        ChangeNotifierProvider(
          lazy: false,
          create: (_) => UpdateController(repository: UpdateRepository(), updater: AppUpdaterService())..start(),
        ),
      ],
      child: Builder(
        builder: (context) {
          // Inicializar el router aquí porque necesitamos el authProvider del context
          if (!_isRouterInitialized) {
            final authProvider = context.read<AuthProvider>();
            final updates = context.read<UpdateController>();
            _router = createAppRouter(authProvider, updates);
            _isRouterInitialized = true;
            _watchUpdates(authProvider, updates);
          }

          return ScreenUtilInit(
            designSize: const Size(393, 852),
            minTextAdapt: true,
            splitScreenMode: true,
            builder: (context, child) {
              return MaterialApp.router(
                title: 'Quick Message Collections D2D',
                debugShowCheckedModeBanner: false,
                theme: appTheme(),
                routerConfig: _router,
                builder: (context, child) {
                  return GestureDetector(
                    onTap: () {
                      FocusManager.instance.primaryFocus?.unfocus();
                    },
                    child: child,
                  );
                },
                localizationsDelegates: const [
                  GlobalMaterialLocalizations.delegate,
                  GlobalWidgetsLocalizations.delegate,
                  GlobalCupertinoLocalizations.delegate,
                ],
                supportedLocales: const [Locale('es', 'MX'), Locale('es')],
                locale: const Locale('es', 'MX'),
              );
            },
          );
        },
      ),
    );
  }
}
