import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../config/app_colors.dart';
import '../../models/driver_route.dart';
import '../../providers/delivery_provider.dart';
import '../../providers/update_controller.dart';
import '../../services/app_updater_service.dart';
import '../../widgets/common/gradient_button.dart';
import '../help/help_support_screen.dart';

const _manrope = 'Manrope';
const _inter = 'Inter';
const _darkGreen = Color(0xFF2E7D32);
const _softGreen = Color(0xFFE8F5E9);
const _textBody = Color(0xFF404040);
const _textMuted = Color(0xFF6B6B6B);
const _errorDark = Color(0xFFB03030);

/// Actualización sin tienda (diseño "Quick Message · Actualizaciones
/// automáticas"): oferta → permiso (1.ª vez) → descarga → instalar, o error.
///
/// Obligatoria (major/minor): no se puede salir. Patch: "Más tarde".
class UpdateScreen extends StatefulWidget {
  const UpdateScreen({super.key});

  @override
  State<UpdateScreen> createState() => _UpdateScreenState();
}

class _UpdateScreenState extends State<UpdateScreen> {
  @override
  void initState() {
    super.initState();
    final controller = context.read<UpdateController>();
    controller.markOptionalOffered();
    controller.prepare();
  }

  Future<void> _start() async {
    // Pausa el recorrido antes de que Android cierre la app (no-op si no hay).
    await context.read<DeliveryProvider>().disconnectRoute(PauseReason.conductor);
    if (!mounted) return;
    await context.read<UpdateController>().startUpdate();
  }

  Future<void> _later() async {
    // Cerrar antes de posponer: snoozeOptional() notifica, el router se
    // refresca y tras el await esta pantalla ya podría no estar montada.
    final updates = context.read<UpdateController>();
    final router = GoRouter.of(context);
    if (router.canPop()) {
      router.pop();
    } else {
      router.go('/home');
    }
    await updates.snoozeOptional();
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<UpdateController>();
    final required = controller.isRequired;

    return PopScope(
      canPop: !required,
      child: Scaffold(
        backgroundColor: Colors.white,
        body: switch (controller.phase) {
          UpdatePhase.offer => _OfferView(controller: controller, onUpdate: _start, onLater: required ? null : _later),
          _ => SafeArea(
            child: Padding(
              padding: EdgeInsets.fromLTRB(24.w, 32.h, 24.w, 26.h),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _Stepper(phase: controller.phase),
                  SizedBox(height: 22.h),
                  _VersionChips(controller: controller),
                  Expanded(
                    child: switch (controller.phase) {
                      UpdatePhase.permission => _PermissionView(onOpenSettings: controller.openPermissionSettings),
                      UpdatePhase.downloading => _DownloadingView(controller: controller),
                      UpdatePhase.readyToInstall => _ReadyView(onInstall: controller.install),
                      _ => _FailedView(controller: controller, onRetry: controller.startUpdate),
                    },
                  ),
                ],
              ),
            ),
          ),
        },
      ),
    );
  }
}

// ---------------------------------------------------------------- oferta

class _OfferView extends StatelessWidget {
  const _OfferView({required this.controller, required this.onUpdate, this.onLater});

  final UpdateController controller;
  final VoidCallback onUpdate;
  final VoidCallback? onLater;

  @override
  Widget build(BuildContext context) {
    final required = onLater == null;
    final changes = controller.changes;
    final sizeMb = controller.apk == null ? null : (controller.apk!.bytes / 1048576).round();
    final plan = context.select<DeliveryProvider, DriverRoute?>((p) => p.currentPlan);
    final routeInProgress = plan != null && plan.startedAt != null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Stack(
          clipBehavior: Clip.none,
          children: [
            Container(
              width: double.infinity,
              padding: EdgeInsets.fromLTRB(24.w, MediaQuery.paddingOf(context).top + 40.h, 24.w, 56.h),
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [AppColors.primaryGreen, Color(0xFF8CC63F), AppColors.secondaryYellow],
                ),
              ),
              child: Column(
                children: [
                  Container(
                    width: 72.w,
                    height: 72.w,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.22),
                      borderRadius: BorderRadius.circular(20.r),
                    ),
                    child: Icon(Icons.system_update_rounded, color: Colors.white, size: 38.sp),
                  ),
                  SizedBox(height: 14.h),
                  Text(
                    required ? 'Actualización necesaria' : 'Actualización disponible',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: _manrope,
                      fontSize: 24.sp,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                      shadows: const [Shadow(color: Color(0x2E000000), blurRadius: 2, offset: Offset(0, 1))],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        Transform.translate(
          offset: Offset(0, -32.h),
          child: Container(
            margin: EdgeInsets.symmetric(horizontal: 20.w),
            padding: EdgeInsets.all(16.w),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16.r),
              boxShadow: const [BoxShadow(color: Color(0x1A000000), blurRadius: 24, offset: Offset(0, 8))],
            ),
            child: Row(
              children: [
                _VersionColumn(label: 'Instalada', version: 'v${controller.installed ?? ''}', highlight: false),
                const Spacer(),
                Icon(Icons.arrow_forward_rounded, color: AppColors.textHint, size: 28.sp),
                const Spacer(),
                _VersionColumn(label: 'Nueva', version: 'v${controller.release?.version ?? ''}', highlight: true),
              ],
            ),
          ),
        ),
        Expanded(
          child: ListView(
            padding: EdgeInsets.fromLTRB(24.w, 0, 24.w, 12.h),
            children: [
              Text(
                required
                    ? 'Para seguir usando Quick Message instala la versión nueva. Toma un par de minutos.'
                    : 'Hay una versión nueva con correcciones. Puedes instalarla ahora o seguir trabajando y hacerlo después.',
                textAlign: TextAlign.center,
                style: TextStyle(fontFamily: _inter, fontSize: 15.sp, height: 1.5, color: const Color(0xFF333333)),
              ),
              if (changes.isNotEmpty) ...[
                SizedBox(height: 16.h),
                Text(
                  'Qué hay de nuevo',
                  style: TextStyle(fontFamily: _inter, fontSize: 14.sp, fontWeight: FontWeight.w700),
                ),
                for (final change in changes)
                  Padding(
                    padding: EdgeInsets.only(top: 10.h),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(Icons.check_rounded, color: _darkGreen, size: 18.sp),
                        SizedBox(width: 10.w),
                        Expanded(
                          child: Text(
                            change,
                            style: TextStyle(fontFamily: _inter, fontSize: 14.sp, height: 1.45, color: _textBody),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
              if (!controller.onWifi && sizeMb != null) ...[
                SizedBox(height: 16.h),
                _Notice(
                  icon: Icons.wifi_rounded,
                  background: const Color(0xFFFFF8E1),
                  foreground: const Color(0xFF5C4A00),
                  iconColor: const Color(0xFF8A6D00),
                  text: [
                    const TextSpan(text: 'Descarga de '),
                    TextSpan(text: '$sizeMb MB', style: const TextStyle(fontWeight: FontWeight.w700)),
                    const TextSpan(text: '. Estás usando datos móviles; si puedes, conéctate a Wi-Fi.'),
                  ],
                ),
              ],
              if (routeInProgress) ...[
                SizedBox(height: 16.h),
                _Notice(
                  icon: Icons.place_outlined,
                  background: const Color(0xFFF0F7F0),
                  foreground: const Color(0xFF1F5E23),
                  iconColor: _darkGreen,
                  text: const [
                    TextSpan(text: 'Tu recorrido se pausará. Al volver toca "'),
                    TextSpan(text: 'Continuar recorrido', style: TextStyle(fontWeight: FontWeight.w700)),
                    TextSpan(text: '" y sigue donde ibas.'),
                  ],
                ),
              ],
            ],
          ),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(24.w, 0, 24.w, 26.h + MediaQuery.paddingOf(context).bottom),
          child: Column(
            children: [
              GradientButton(text: 'Actualizar ahora', onPressed: onUpdate, height: 50.h),
              SizedBox(height: 12.h),
              if (required)
                Text(
                  'No podrás usar la app hasta actualizar.',
                  style: TextStyle(fontFamily: _inter, fontSize: 12.sp, color: _textMuted),
                )
              else
                TextButton(
                  onPressed: onLater,
                  child: Text(
                    'Más tarde',
                    style: TextStyle(
                      fontFamily: _inter,
                      fontSize: 15.sp,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _VersionColumn extends StatelessWidget {
  const _VersionColumn({required this.label, required this.version, required this.highlight});

  final String label;
  final String version;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: highlight ? CrossAxisAlignment.end : CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontFamily: _inter,
            fontSize: 12.sp,
            fontWeight: highlight ? FontWeight.w600 : FontWeight.w400,
            color: highlight ? _darkGreen : _textMuted,
          ),
        ),
        SizedBox(height: 4.h),
        Text(
          version,
          style: TextStyle(
            fontFamily: _manrope,
            fontSize: 20.sp,
            fontWeight: highlight ? FontWeight.w800 : FontWeight.w700,
            color: highlight ? _darkGreen : AppColors.textSecondary,
          ),
        ),
      ],
    );
  }
}

class _Notice extends StatelessWidget {
  const _Notice({
    required this.icon,
    required this.background,
    required this.foreground,
    required this.iconColor,
    required this.text,
  });

  final IconData icon;
  final Color background;
  final Color foreground;
  final Color iconColor;
  final List<InlineSpan> text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.all(12.w),
      decoration: BoxDecoration(color: background, borderRadius: BorderRadius.circular(12.r)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: iconColor, size: 18.sp),
          SizedBox(width: 10.w),
          Expanded(
            child: Text.rich(
              TextSpan(children: text),
              style: TextStyle(fontFamily: _inter, fontSize: 13.sp, height: 1.45, color: foreground),
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------- pasos

class _Stepper extends StatelessWidget {
  const _Stepper({required this.phase});

  final UpdatePhase phase;

  @override
  Widget build(BuildContext context) {
    // Permiso → Descarga → Instalar. Un error se marca en el paso de descarga.
    final failed = phase == UpdatePhase.failed;
    final current = switch (phase) {
      UpdatePhase.permission => 0,
      UpdatePhase.downloading || UpdatePhase.failed => 1,
      _ => 2,
    };
    const labels = ['Permiso', 'Descarga', 'Instalar'];
    Color barColor(int i) {
      if (failed && i == current) return const Color(0xFFE07A7A);
      return i <= current ? AppColors.primaryGreen : AppColors.dividerGray;
    }

    return Column(
      children: [
        Row(
          children: [
            for (var i = 0; i < 3; i++) ...[
              if (i > 0) SizedBox(width: 6.w),
              Expanded(
                child: Container(
                  height: 4.h,
                  decoration: BoxDecoration(color: barColor(i), borderRadius: BorderRadius.circular(2.r)),
                ),
              ),
            ],
          ],
        ),
        SizedBox(height: 6.h),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            for (var i = 0; i < 3; i++)
              Text(
                labels[i],
                style: TextStyle(
                  fontFamily: _inter,
                  fontSize: 12.sp,
                  fontWeight: i == current ? FontWeight.w700 : FontWeight.w400,
                  color: i == current ? (failed ? _errorDark : _darkGreen) : _textMuted,
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _VersionChips extends StatelessWidget {
  const _VersionChips({required this.controller});

  final UpdateController controller;

  @override
  Widget build(BuildContext context) {
    Widget chip(String text, Color bg, Color fg) => Container(
      padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 6.h),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(999)),
      child: Text(
        text,
        style: TextStyle(fontFamily: _manrope, fontSize: 14.sp, fontWeight: FontWeight.w700, color: fg),
      ),
    );
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        chip('v${controller.installed ?? ''}', AppColors.backgroundGray, AppColors.textSecondary),
        Padding(
          padding: EdgeInsets.symmetric(horizontal: 8.w),
          child: Icon(Icons.arrow_forward_rounded, size: 18.sp, color: AppColors.textHint),
        ),
        chip('v${controller.release?.version ?? ''}', _softGreen, _darkGreen),
      ],
    );
  }
}

Widget _title(String text, {double top = 28}) => Padding(
  padding: EdgeInsets.only(top: top.h),
  child: Text(
    text,
    textAlign: TextAlign.center,
    style: TextStyle(fontFamily: _manrope, fontSize: 22.sp, fontWeight: FontWeight.w800, height: 1.25),
  ),
);

Widget _paragraph(List<InlineSpan> spans, {TextAlign align = TextAlign.center}) => Padding(
  padding: EdgeInsets.only(top: 10.h),
  child: Text.rich(
    TextSpan(children: spans),
    textAlign: align,
    style: TextStyle(fontFamily: _inter, fontSize: 15.sp, height: 1.5, color: _textBody),
  ),
);

const _bold = TextStyle(fontWeight: FontWeight.w700);

Widget _badge(IconData icon, Color bg, Color fg) => Center(
  child: Container(
    margin: EdgeInsets.only(top: 56.h),
    width: 112.w,
    height: 112.w,
    decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(32.r)),
    child: Icon(icon, size: 56.sp, color: fg),
  ),
);

// ---------------------------------------------------------------- permiso

class _PermissionView extends StatelessWidget {
  const _PermissionView({required this.onOpenSettings});

  final Future<void> Function() onOpenSettings;

  @override
  Widget build(BuildContext context) {
    Widget step(int n, List<InlineSpan> text) => Padding(
      padding: EdgeInsets.only(top: 10.h),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 22.w,
            height: 22.w,
            alignment: Alignment.center,
            decoration: const BoxDecoration(color: _softGreen, shape: BoxShape.circle),
            child: Text(
              '$n',
              style: TextStyle(fontSize: 12.sp, fontWeight: FontWeight.w700, color: _darkGreen),
            ),
          ),
          SizedBox(width: 10.w),
          Expanded(
            child: Text.rich(
              TextSpan(children: text),
              style: TextStyle(fontFamily: _inter, fontSize: 14.sp, height: 1.45, color: _textBody),
            ),
          ),
        ],
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: ListView(
            children: [
              SizedBox(height: 8.h),
              Text(
                'Permite que Quick Message instale su actualización',
                style: TextStyle(fontFamily: _manrope, fontSize: 24.sp, fontWeight: FontWeight.w800, height: 1.25),
              ),
              _paragraph(const [
                TextSpan(text: 'Android lo pide solo la primera vez. Abriremos los ajustes; activa la opción y regresa con el botón atrás.'),
              ], align: TextAlign.start),
              SizedBox(height: 24.h),
              Container(
                padding: EdgeInsets.all(16.w),
                decoration: BoxDecoration(
                  color: const Color(0xFFFAFAFA),
                  border: Border.all(color: AppColors.dividerGray),
                  borderRadius: BorderRadius.circular(16.r),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'ASÍ SE VE EN AJUSTES',
                      style: TextStyle(fontSize: 12.sp, fontWeight: FontWeight.w700, color: _textMuted, letterSpacing: .5),
                    ),
                    SizedBox(height: 14.h),
                    Row(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(10.r),
                          child: Image.asset('assets/images/icon_only.png', width: 40.w, height: 40.w),
                        ),
                        SizedBox(width: 12.w),
                        Text('Quick Message', style: TextStyle(fontSize: 16.sp, fontWeight: FontWeight.w600)),
                      ],
                    ),
                    SizedBox(height: 14.h),
                    Container(
                      padding: EdgeInsets.all(14.w),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12.r),
                        border: Border.all(color: AppColors.primaryGreen, width: 2),
                      ),
                      child: Row(
                        children: [
                          Expanded(child: Text('Permitir / Confiar en esta fuente', style: TextStyle(fontSize: 15.sp))),
                          IgnorePointer(
                            child: Switch(value: true, onChanged: (_) {}, activeTrackColor: AppColors.primaryGreen),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(height: 8.h),
              step(1, const [TextSpan(text: 'Toca "Ir a ajustes".')]),
              step(2, const [
                TextSpan(text: 'Activa el interruptor. Según el teléfono dice "'),
                TextSpan(text: 'Permitir de esta fuente', style: _bold),
                TextSpan(text: '" o "'),
                TextSpan(text: 'Confiar en esta fuente', style: _bold),
                TextSpan(text: '".'),
              ]),
              step(3, const [TextSpan(text: 'Regresa: la descarga empieza sola.')]),
            ],
          ),
        ),
        GradientButton(text: 'Ir a ajustes', onPressed: onOpenSettings, height: 50.h),
      ],
    );
  }
}

// ---------------------------------------------------------------- descarga

class _DownloadingView extends StatelessWidget {
  const _DownloadingView({required this.controller});

  final UpdateController controller;

  @override
  Widget build(BuildContext context) {
    final progress = controller.progress;
    final fraction = progress?.fraction ?? 0;
    String mb(int bytes) => (bytes / 1048576).toStringAsFixed(1);

    return Column(
      children: [
        SizedBox(height: 56.h),
        SizedBox(
          width: 188.w,
          height: 188.w,
          child: Stack(
            fit: StackFit.expand,
            children: [
              CircularProgressIndicator(
                value: progress == null ? null : fraction,
                strokeWidth: 16.w,
                color: AppColors.primaryGreen,
                backgroundColor: const Color(0xFFEEF2EE),
              ),
              Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    '${(fraction * 100).floor()}%',
                    style: TextStyle(fontFamily: _manrope, fontSize: 40.sp, fontWeight: FontWeight.w800),
                  ),
                  if (progress != null && progress.total > 0)
                    Text(
                      '${mb(progress.received)} de ${mb(progress.total)} MB',
                      style: TextStyle(fontFamily: _inter, fontSize: 13.sp, color: _textMuted),
                    ),
                ],
              ),
            ],
          ),
        ),
        _title('Descargando la versión ${controller.release?.version ?? ''}', top: 34),
        _paragraph(const [
          TextSpan(text: 'Deja la app abierta; si se corta la señal, la descarga continúa donde quedó.'),
        ]),
        const Spacer(),
        _Notice(
          icon: Icons.verified_user_outlined,
          background: AppColors.backgroundGray,
          foreground: _textBody,
          iconColor: AppColors.textSecondary,
          text: const [
            TextSpan(text: 'Al terminar comprobamos que el archivo esté completo y sea el oficial antes de instalarlo.'),
          ],
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------- instalar

class _ReadyView extends StatelessWidget {
  const _ReadyView({required this.onInstall});

  final Future<void> Function() onInstall;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: ListView(
            children: [
              _badge(Icons.verified_user_outlined, _softGreen, _darkGreen),
              _title('Descarga verificada'),
              _paragraph(const [
                TextSpan(text: 'En la siguiente pantalla de Android toca "'),
                TextSpan(text: 'Actualizar', style: _bold),
                TextSpan(text: '" (en algunos teléfonos dice "'),
                TextSpan(text: 'Instalar', style: _bold),
                TextSpan(text: '"). La app se cerrará y volverá a abrir ya actualizada.'),
              ]),
              SizedBox(height: 26.h),
              Container(
                padding: EdgeInsets.all(14.w),
                decoration: BoxDecoration(
                  border: Border.all(color: const Color(0xFFB9DDBB)),
                  borderRadius: BorderRadius.circular(16.r),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'ASÍ SE VE EL AVISO DE ANDROID',
                      style: TextStyle(fontSize: 12.sp, fontWeight: FontWeight.w700, color: _textMuted, letterSpacing: .5),
                    ),
                    SizedBox(height: 10.h),
                    Row(
                      children: [
                        Image.asset('assets/images/icon_only.png', width: 32.w, height: 32.w),
                        SizedBox(width: 10.w),
                        Text('¿Quieres actualizar esta app?', style: TextStyle(fontSize: 14.sp)),
                      ],
                    ),
                    SizedBox(height: 10.h),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        Text('Cancelar', style: TextStyle(fontSize: 14.sp, fontWeight: FontWeight.w700, color: _textMuted)),
                        SizedBox(width: 18.w),
                        Container(
                          padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 2.h),
                          decoration: BoxDecoration(
                            border: Border.all(color: AppColors.primaryGreen, width: 2),
                            borderRadius: BorderRadius.circular(8.r),
                          ),
                          child: Text(
                            'Actualizar',
                            style: TextStyle(fontSize: 14.sp, fontWeight: FontWeight.w700, color: const Color(0xFF1A7F9C)),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              SizedBox(height: 14.h),
              _paragraph(const [
                TextSpan(text: 'Si aparece '),
                TextSpan(text: 'Google Play Protect', style: _bold),
                TextSpan(text: ', toca "'),
                TextSpan(text: 'Más detalles', style: _bold),
                TextSpan(text: '" y luego "'),
                TextSpan(text: 'Instalar sin analizar', style: _bold),
                TextSpan(text: '". Es la app oficial de Quick Message y ya la verificamos.'),
              ]),
            ],
          ),
        ),
        _Notice(
          icon: Icons.info_outline_rounded,
          background: const Color(0xFFFFF8E1),
          foreground: const Color(0xFF5C4A00),
          iconColor: const Color(0xFF8A6D00),
          text: const [
            TextSpan(text: '¿Tocaste "'),
            TextSpan(text: 'Cancelar', style: _bold),
            TextSpan(text: '"? No pasa nada: el archivo ya está guardado, vuelve a tocar "'),
            TextSpan(text: 'Instalar actualización', style: _bold),
            TextSpan(text: '".'),
          ],
        ),
        SizedBox(height: 10.h),
        GradientButton(text: 'Instalar actualización', onPressed: onInstall, height: 50.h),
      ],
    );
  }
}

// ---------------------------------------------------------------- error

class _FailedView extends StatelessWidget {
  const _FailedView({required this.controller, required this.onRetry});

  final UpdateController controller;
  final Future<void> Function() onRetry;

  @override
  Widget build(BuildContext context) {
    final percent = ((controller.progress?.fraction ?? 0) * 100).floor();
    final needMb = ((controller.apk?.bytes ?? 0) / 1048576 + 10).round();
    final (IconData icon, String title, List<InlineSpan> text) = switch (controller.failure) {
      UpdateFailureKind.sinEspacio => (
        Icons.sd_storage_outlined,
        'No hay espacio suficiente',
        [TextSpan(text: 'Libera $needMb MB en el teléfono e intenta de nuevo.')],
      ),
      UpdateFailureKind.archivoDanado => (
        Icons.report_gmailerrorred_rounded,
        'El archivo llegó dañado',
        const [TextSpan(text: 'Se borra y se descarga otra vez al reintentar.')],
      ),
      UpdateFailureKind.sinApkParaTelefono => (
        Icons.phonelink_erase_rounded,
        'No hay actualización para este teléfono',
        const [TextSpan(text: 'Avisa a soporte para que te la envíen.')],
      ),
      UpdateFailureKind.instalador => (
        Icons.install_mobile_rounded,
        'No se pudo abrir el instalador',
        const [TextSpan(text: 'El archivo sigue guardado. Intenta de nuevo.')],
      ),
      _ => (
        Icons.wifi_off_rounded,
        'Se perdió la conexión',
        [
          const TextSpan(text: 'La descarga quedó en '),
          TextSpan(text: '$percent%', style: _bold),
          const TextSpan(text: ' y se guardó. Al reintentar continúa desde donde se quedó.'),
        ],
      ),
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: ListView(
            children: [
              _badge(icon, const Color(0xFFFDECEC), _errorDark),
              _title(title),
              _paragraph(text),
            ],
          ),
        ),
        GradientButton(text: 'Reintentar', onPressed: onRetry, height: 50.h),
        TextButton(
          onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const HelpSupportScreen())),
          child: Text(
            'Contactar a soporte',
            style: TextStyle(fontFamily: _inter, fontSize: 14.sp, fontWeight: FontWeight.w600, color: const Color(0xFF1A7F9C)),
          ),
        ),
      ],
    );
  }
}
