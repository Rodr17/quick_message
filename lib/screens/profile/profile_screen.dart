import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import '../../providers/delivery_provider.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';
import '../../config/app_colors.dart';
import '../../config/app_text_styles.dart';
import '../../config/app_spacing.dart';
import '../../providers/auth_provider.dart';
import '../../providers/update_controller.dart';
import '../../widgets/common/app_version_label.dart';
import '../../services/storage_service.dart';
import '../../utils/user_facing_error.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  File? _avatarImage;
  bool _isUploadingAvatar = false;

  Future<void> _pickImage(ImageSource source) async {
    try {
      final picker = ImagePicker();
      final pickedFile = await picker.pickImage(source: source, maxWidth: 800, maxHeight: 800, imageQuality: 85);

      if (pickedFile == null || !mounted) return;

      setState(() {
        _avatarImage = File(pickedFile.path);
        _isUploadingAvatar = true;
      });

      final authProvider = context.read<AuthProvider>();
      final uid = authProvider.firebaseUser?.uid;
      if (uid == null) return;

      final storageService = StorageService();
      final avatarUrl = await storageService.uploadAvatar(_avatarImage!, uid);

      await authProvider.updateUserProfile({'avatarUrl': avatarUrl});

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Foto de perfil actualizada'), backgroundColor: AppColors.primaryGreen),
      );
    } catch (e, st) {
      final message = UserFacingError.report(e, st, AppAction.actualizarPerfil);
      if (!mounted) return;
      setState(() => _avatarImage = null);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message), backgroundColor: AppColors.errorRed));
    } finally {
      if (mounted) setState(() => _isUploadingAvatar = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.backgroundWhite,
      appBar: AppBar(
        backgroundColor: AppColors.backgroundWhite,
        elevation: 0,
        centerTitle: true,
        title: Text('Perfil y Ajustes'),
        titleTextStyle: AppTextStyles.appBarTitle.copyWith(fontFamily: 'Inter', fontSize: 18.sp),
        shape: Border(
          bottom: BorderSide(color: AppColors.textHint, width: .5.w),
        ),
      ),
      body: Consumer<AuthProvider>(
        builder: (context, authProvider, child) {
          final user = authProvider.appUser;
          bool isSelectedNotify = true;
          bool isSelectedEmailNotify = false;

          return SingleChildScrollView(
            child: Container(
              padding: EdgeInsets.only(
                left: AppSpacing.pagePaddingHorizontal,
                right: AppSpacing.pagePaddingHorizontal,
                bottom: AppSpacing.pagePaddingVertical,
              ),
              child: Column(
                children: [
                  SizedBox(height: 10.h),

                  // Avatar centrado
                  Stack(
                    children: [
                      CircleAvatar(
                        radius: 50.r,
                        backgroundImage: _avatarImage != null
                            ? FileImage(_avatarImage!) as ImageProvider
                            : user?.avatarUrl != null
                            ? NetworkImage(user!.avatarUrl!)
                            : null,
                        backgroundColor: const Color(0xFFD9D9D9),
                        child: _isUploadingAvatar
                            ? const CircularProgressIndicator(color: Colors.white, strokeWidth: 2)
                            : (_avatarImage == null && user?.avatarUrl == null)
                            ? Icon(Icons.person, color: Colors.white, size: 50.sp)
                            : null,
                      ),

                      Positioned(
                        bottom: 0,
                        right: 0,
                        child: GestureDetector(
                          onTap: () => _showImageSourceDialog(),
                          child: Container(
                            width: 24.w,
                            height: AppSpacing.xxl,
                            padding: EdgeInsets.all(5.r),
                            decoration: ShapeDecoration(
                              color: Color(0xFFE5E7EB),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5.r)),
                            ),
                            child: SvgPicture.asset('assets/icons/common/edit-16.svg'),
                          ),
                        ),
                      ),
                    ],
                  ),

                  SizedBox(height: 5.h),

                  // Nombre de usuario
                  Text(
                    user?.fullName ?? 'Usuario',
                    style: AppTextStyles.heading1.copyWith(
                      fontFamily: 'Inter',
                      fontWeight: FontWeight.w600,
                      height: 1.h,
                    ),
                    textAlign: TextAlign.center,
                  ),

                  // Rol
                  Text(
                    'Cartero',
                    style: AppTextStyles.bodyLarge.copyWith(fontFamily: 'Inter', color: const Color(0xFF6D6E71)),
                    textAlign: TextAlign.center,
                  ),

                  SizedBox(height: AppSpacing.lg),

                  // Notification settings section
                  Container(
                    decoration: BoxDecoration(
                      border: Border(
                        top: BorderSide(color: const Color(0xFFF4F4F4), width: 1.w),
                      ),
                    ),
                    child: Padding(
                      padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: AppSpacing.md),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Ajustes de notificaciones',
                            style: AppTextStyles.bodyMedium.copyWith(color: const Color(0xFF171717), height: 1.43.h),
                          ),

                          SizedBox(height: 10.h),

                          _buildSwitchItem(
                            context,
                            Image.asset(_getIconPath('Notificación'), width: 20.w, height: 20.h),
                            'Recibir notificaciones',
                            isSelectedNotify,
                            (value) {
                              setState(() {
                                isSelectedNotify = !value;
                              });
                            },
                          ),
                          SizedBox(height: AppSpacing.md),

                          _buildSwitchItem(
                            context,
                            Image.asset(_getIconPath('Correo'), width: 20.w, height: 20.h),
                            'Notificaciones de email',
                            isSelectedEmailNotify,
                            (value) {
                              isSelectedEmailNotify = !value;
                              setState(() {});
                            },
                          ),
                        ],
                      ),
                    ),
                  ),

                  SizedBox(height: AppSpacing.xs),

                  // Sección de información de contacto
                  Container(
                    decoration: BoxDecoration(
                      border: Border(
                        top: BorderSide(color: const Color(0xFFF4F4F4), width: 1.w),
                      ),
                    ),
                    child: Padding(
                      padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: AppSpacing.md),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Información de contacto',
                            style: AppTextStyles.bodyMedium.copyWith(color: const Color(0xFF171717)),
                          ),

                          SizedBox(height: 10.h),

                          _buildInfoItem(
                            context,
                            'Correo',
                            user?.email ?? '-',
                            Image.asset(_getIconPath('Correo'), width: 20.w, height: 20.h),
                          ),
                          SizedBox(height: AppSpacing.md),
                          _buildInfoItem(
                            context,
                            'Teléfono',
                            user?.phoneNumber ?? '-',
                            RotatedBox(
                              quarterTurns: 3,
                              child: SvgPicture.asset(_getIconPath('Teléfono'), width: 20.w, height: 20.h),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  SizedBox(height: AppSpacing.xs),

                  // Información bancaria
                  Container(
                    decoration: BoxDecoration(
                      border: Border(
                        top: BorderSide(color: const Color(0xFFF4F4F4), width: 1.w),
                      ),
                    ),
                    child: Padding(
                      padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: AppSpacing.md),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Información bancaria',
                            style: AppTextStyles.bodyMedium.copyWith(color: const Color(0xFF171717)),
                          ),

                          SizedBox(height: 10.h),

                          _buildActionItem(
                            context,
                            'Tarjeta',
                            Image.asset(_getIconPath('Tarjeta'), width: 20.w, height: 20.h),
                            () {
                              context.pushNamed('bank-card');
                            },
                          ),

                          SizedBox(height: AppSpacing.md),

                          _buildActionItem(
                            context,
                            'Historial de pagos',
                            Image.asset(_getIconPath('Historial de pagos'), width: 20.w, height: 20.h),
                            () {
                              context.pushNamed('payments-history');
                            },
                          ),
                        ],
                      ),
                    ),
                  ),

                  SizedBox(height: AppSpacing.xs),

                  // Preferences section
                  Container(
                    decoration: BoxDecoration(
                      border: Border(
                        top: BorderSide(color: const Color(0xFFF4F4F4), width: 1.w),
                      ),
                    ),
                    child: Padding(
                      padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: AppSpacing.md),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Preferencias',
                            style: AppTextStyles.bodyMedium.copyWith(color: const Color(0xFF171717)),
                          ),
                          SizedBox(height: 12.h),
                          Container(
                            padding: EdgeInsets.only(left: 6.w),
                            child: Column(
                              children: [
                                _buildActionItem(
                                  context,
                                  'Ayuda y Soporte',
                                  Image.asset(_getIconPath('Ayuda y Soporte'), width: 20.w, height: 20.h),
                                  () {
                                    context.pushNamed('help-support');
                                  },
                                ),

                                SizedBox(height: AppSpacing.md),

                                _buildActionItem(
                                  context,
                                  'Términos y Condiciones',
                                  Image.asset(_getIconPath('Términos y Condiciones'), width: 20.w, height: 20.h),
                                  () {
                                    context.pushNamed('terms');
                                  },
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  SizedBox(height: 25.h),

                  // Logout button
                  Container(
                    width: double.infinity,
                    height: 47.h,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFF41A448), Color(0xFFE4E53C)],
                        begin: Alignment.centerLeft,
                        end: Alignment.centerRight,
                      ),
                      borderRadius: BorderRadius.circular(10.r),
                    ),
                    child: ElevatedButton(
                      onPressed: () async {
                        // Cancelar listeners de Firestore ANTES de cerrar sesión:
                        // con las reglas cerradas, un listener vivo sin sesión
                        // falla con PERMISSION_DENIED.
                        await context.read<DeliveryProvider>().resetForSignOut();
                        await authProvider.signOut();
                        if (context.mounted) {
                          context.goNamed('login');
                        }
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.transparent,
                        shadowColor: Colors.transparent,
                        padding: EdgeInsets.zero,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10.r)),
                      ),
                      child: Text(
                        'Cerrar sesión',
                        style: TextStyle(
                          fontFamily: 'Manrope',
                          fontSize: 20.sp,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                  SizedBox(height: 16.h),
                  const _UpdateAvailableChip(),
                  const AppVersionLabel(prefix: 'Quick Message D2D · '),
                  SizedBox(height: 22.h),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildInfoItem(BuildContext context, String label, String? value, Widget icon) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      spacing: 8.w,
      children: [
        icon,

        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: AppTextStyles.bodyMedium.copyWith(color: const Color(0xFF404040))),

              SizedBox(height: 3.h),

              if (value != null) Text(value, style: AppTextStyles.bodySmall.copyWith(color: const Color(0xFF737373))),
            ],
          ),
        ),
      ],
    );
  }

  String _getIconPath(String label) {
    switch (label) {
      case 'Tarjeta':
        return 'assets/icons/common/card-bank.png';
      case 'Correo':
        return 'assets/icons/common/email.png';
      case 'Teléfono':
        return 'assets/icons/common/phone.svg';
      case 'Ayuda y Soporte':
        return 'assets/icons/common/help.png';
      case 'Términos y Condiciones':
        return 'assets/icons/common/terms.png';
      case 'Notificación':
        return 'assets/icons/common/bell.png';
      case 'Historial de pagos':
        return 'assets/icons/common/money.png';
      default:
        return '';
    }
  }

  Widget _buildSwitchItem(BuildContext context, Widget icon, String label, bool value, Function(bool) onChanged) {
    return Row(
      spacing: 8.w,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        icon,

        Expanded(
          child: Text(label, style: AppTextStyles.bodyMedium.copyWith(color: const Color(0xFF404040))),
        ),

        // Switch
        Switch.adaptive(
          value: value,
          onChanged: onChanged,
          thumbColor: WidgetStatePropertyAll(Colors.white),
          activeTrackColor: const Color(0xFF41A448),
          inactiveTrackColor: const Color(0xFFE5E5E5),
          materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
          trackOutlineWidth: WidgetStatePropertyAll(-1),
        ),
        // Container(
        //   width: 36.w,
        //   height: 20.h,
        //   decoration: BoxDecoration(
        //     color: value ? const Color(0xFF41A448) : const Color(0xFFE5E5E5),
        //     borderRadius: BorderRadius.circular(10.r),
        //   ),
        //   child: Stack(
        //     children: [
        //       AnimatedPositioned(
        //         duration: const Duration(milliseconds: 200),
        //         left: value ? 16.w : 2.w,
        //         top: 2.h,
        //         child: Container(
        //           width: 16.w,
        //           height: AppSpacing.lg,
        //           decoration: BoxDecoration(color: Colors.white, shape: BoxShape.circle),
        //         ),
        //       ),
        //     ],
        //   ),
        // ),
      ],
    );
  }

  Widget _buildActionItem(BuildContext context, String label, Widget icon, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Row(
        spacing: 8.w,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          icon,

          Expanded(
            child: Text(label, style: AppTextStyles.bodyMedium.copyWith(color: const Color(0xFF404040))),
          ),
          Icon(Icons.chevron_right, size: 20.sp, color: const Color(0xFFD4D4D4)),
        ],
      ),
    );
  }

  void _showImageSourceDialog() {
    showModalBottomSheet(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(height: 20.h),

            // Indicador de arrastre (drag handle)
            Center(
              child: Container(
                width: 100.w,
                height: 5.h,
                decoration: BoxDecoration(color: const Color(0xFFD9D9D9), borderRadius: BorderRadius.circular(2.r)),
              ),
            ),

            SizedBox(height: 10.h),

            Center(child: Text('Foto de perfil', style: AppTextStyles.heading3)),

            SizedBox(height: 13.h),

            Wrap(
              children: [
                ListTile(
                  contentPadding: EdgeInsets.symmetric(horizontal: 23.w, vertical: AppSpacing.xs),
                  leading: SizedBox(
                    width: 25.w,
                    height: 25.h,
                    child: Image.asset('assets/icons/common/camera.png', fit: BoxFit.contain),
                  ),
                  title: Text('Tomar foto', style: AppTextStyles.bodyLarge.copyWith(fontFamily: 'Inter')),
                  onTap: () {
                    context.pop();

                    _pickImage(ImageSource.camera);
                  },
                ),

                ListTile(
                  contentPadding: EdgeInsets.symmetric(horizontal: 23.w, vertical: AppSpacing.xs),
                  leading: SizedBox(
                    width: 25.w,
                    height: 25.h,
                    child: SvgPicture.asset('assets/icons/common/document-folder-24.svg', fit: BoxFit.contain),
                  ),
                  title: Text('Seleccionar de galería', style: AppTextStyles.bodyLarge.copyWith(fontFamily: 'Inter')),
                  onTap: () {
                    context.pop();

                    _pickImage(ImageSource.gallery);
                  },
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Aviso en el Perfil cuando hay un patch opcional (el conductor lo pospuso).
class _UpdateAvailableChip extends StatelessWidget {
  const _UpdateAvailableChip();

  @override
  Widget build(BuildContext context) {
    final version = context.select<UpdateController, String?>((c) => c.hasUpdate ? c.release?.version.toString() : null);
    if (version == null) return const SizedBox.shrink();
    return Padding(
      padding: EdgeInsets.only(bottom: 10.h),
      child: TextButton.icon(
        onPressed: () => context.push('/actualizar'),
        icon: Icon(Icons.system_update_rounded, size: 18.sp, color: const Color(0xFF2E7D32)),
        label: Text(
          'Actualización disponible: v$version',
          style: TextStyle(fontFamily: 'Inter', fontSize: 14.sp, fontWeight: FontWeight.w600, color: const Color(0xFF2E7D32)),
        ),
        style: TextButton.styleFrom(
          backgroundColor: const Color(0xFFE8F5E9),
          minimumSize: Size(0, 44.h),
          padding: EdgeInsets.symmetric(horizontal: 14.w),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
        ),
      ),
    );
  }
}
