import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_svg/svg.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import '../../../../config/app_text_styles.dart';
import '../../../../config/app_spacing.dart';
import '../../../../widgets/common/gradient_button.dart';
import '../../../../widgets/common/custom_input_field.dart';

class Step2Profile extends StatefulWidget {
  final Function(Map<String, dynamic>) onNext;

  const Step2Profile({super.key, required this.onNext});

  @override
  State<Step2Profile> createState() => _Step2ProfileState();
}

class _Step2ProfileState extends State<Step2Profile> {
  final _formKey = GlobalKey<FormState>();
  final _fullNameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _dateController = TextEditingController();

  String _selectedGender = 'Masculino';
  File? _avatarImage;
  DateTime? _selectedDate;

  final List<String> _genders = ['Masculino', 'Femenino', 'Otro'];

  Future<void> _pickImage(ImageSource source) async {
    try {
      final picker = ImagePicker();
      final pickedFile = await picker.pickImage(source: source, maxWidth: 800, maxHeight: 800, imageQuality: 85);

      if (pickedFile != null) {
        setState(() {
          _avatarImage = File(pickedFile.path);
        });
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error al seleccionar imagen: $e')));
    }
  }

  Future<void> _selectDate() async {
    final eighteenYearsAgo = DateTime.now().subtract(const Duration(days: 365 * 18));
    final hundredYearsAgo = DateTime.now().subtract(const Duration(days: 365 * 100));

    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: eighteenYearsAgo,
      firstDate: hundredYearsAgo,
      lastDate: eighteenYearsAgo,
      locale: const Locale('es', 'MX'),
      helpText: 'Selecciona tu fecha de nacimiento',
      cancelText: 'Cancelar',
      confirmText: 'Aceptar',
    );

    if (picked != null) {
      setState(() {
        _selectedDate = picked;
        _dateController.text = DateFormat('dd/MM/yyyy').format(picked);
      });
    }
  }

  Future<void> _handleNext() async {
    if (!_formKey.currentState!.validate()) return;

    if (_selectedDate == null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Por favor selecciona tu fecha de nacimiento')));
      return;
    }

    // Don't upload now, just pass the File object
    // It will be uploaded after user registration with proper userId
    widget.onNext({
      'fullName': _fullNameController.text.trim(),
      'phoneNumber': _phoneController.text.trim(),
      'gender': _selectedGender,
      'dateOfBirth': _selectedDate,
      'avatarFile': _avatarImage, // Pass the File, not URL
    });
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: EdgeInsets.symmetric(horizontal: AppSpacing.pagePaddingHorizontal),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Título con icono
                  Row(
                    children: [
                      SizedBox(
                        width: 30.w,
                        height: 30.h,
                        child: Image.asset('assets/icons/steps/step2_icon.png', fit: BoxFit.contain),
                      ),

                      SizedBox(width: 15.w),

                      Text('Completa tu perfil', style: AppTextStyles.heading2),
                    ],
                  ),

                  SizedBox(height: AppSpacing.sm),

                  Text(
                    'No te preocupes, solo tú puedes ver tus datos personales. Nadie más podrá verlos a excepción de Quick Message.',
                    style: AppTextStyles.bodyMedium,
                  ),

                  SizedBox(height: AppSpacing.lg),

                  // Avatar
                  Center(
                    child: SizedBox(
                      width: 100.w,
                      height: 100.h,
                      child: Stack(
                        children: [
                          ClipOval(
                            child: CircleAvatar(
                              radius: 60.r,
                              backgroundColor: const Color(0xFF90caf9),
                              backgroundImage: _avatarImage != null ? FileImage(_avatarImage!) : null,
                              child: _avatarImage == null
                                  ? Stack(
                                      children: [
                                        Positioned(
                                          left: -9.w,
                                          bottom: -20.h,
                                          child: Icon(Icons.person, size: 120.r, color: const Color(0xFF64b5f6)),
                                        ),
                                      ],
                                    )
                                  : null,
                            ),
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
                    ),
                  ),

                  SizedBox(height: AppSpacing.lg),

                  CustomInputField(
                    label: 'Nombre completo',
                    controller: _fullNameController,
                    hintText: 'Escribe tu nombre completo',
                    validator: (value) {
                      if (value == null || value.isEmpty) {
                        return 'Por favor ingresa tu nombre';
                      }
                      return null;
                    },
                  ),

                  SizedBox(height: AppSpacing.md),

                  CustomInputField(
                    label: 'Número telefónico',
                    controller: _phoneController,
                    hintText: 'Número telefónico',
                    keyboardType: TextInputType.phone,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    validator: (value) {
                      if (value == null || value.isEmpty) {
                        return 'Por favor ingresa tu teléfono';
                      }
                      if (value.length != 10) {
                        return 'El teléfono debe tener 10 dígitos';
                      }
                      return null;
                    },
                  ),

                  SizedBox(height: AppSpacing.md),

                  // Gender dropdown
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Género', style: AppTextStyles.inputLabel),

                      SizedBox(height: AppSpacing.xs),

                      DropdownButtonFormField<String>(
                        initialValue: _selectedGender,
                        decoration: InputDecoration(
                          contentPadding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 15.h),
                        ),
                        items: _genders.map((gender) {
                          return DropdownMenuItem(
                            value: gender,
                            child: Text(gender, style: AppTextStyles.inputText),
                          );
                        }).toList(),
                        onChanged: (value) {
                          setState(() => _selectedGender = value!);
                        },
                      ),
                    ],
                  ),

                  SizedBox(height: AppSpacing.md),

                  CustomInputField(
                    label: 'Fecha de nacimiento',
                    controller: _dateController,
                    hintText: '01/01/2000',
                    onTap: _selectDate,
                    suffixIcon: const Icon(Icons.calendar_today),
                    validator: (value) {
                      if (value == null || value.isEmpty) {
                        return 'Por favor selecciona tu fecha de nacimiento';
                      }
                      return null;
                    },
                  ),

                  SizedBox(height: AppSpacing.xxxl),
                ],
              ),
            ),
          ),
        ),
        // Botón al final de la pantalla
        Padding(
          padding: AppSpacing.pagePadding,
          child: Column(
            children: [
              GradientButton(text: 'Continuar', onPressed: _handleNext),
            ],
          ),
        ),
      ],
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

  @override
  void dispose() {
    _fullNameController.dispose();
    _phoneController.dispose();
    _dateController.dispose();
    super.dispose();
  }
}
