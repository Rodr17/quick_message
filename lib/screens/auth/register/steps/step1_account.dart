import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import '../../../../config/app_text_styles.dart';
import '../../../../config/app_spacing.dart';
import '../../../../widgets/common/gradient_button.dart';
import '../../../../widgets/common/custom_input_field.dart';

class Step1Account extends StatefulWidget {
  final Function(Map<String, dynamic>) onNext;

  const Step1Account({super.key, required this.onNext});

  @override
  State<Step1Account> createState() => _Step1AccountState();
}

class _Step1AccountState extends State<Step1Account> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  void _handleNext() {
    if (_formKey.currentState!.validate()) {
      widget.onNext({'email': _emailController.text.trim(), 'password': _passwordController.text});
    }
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
                        child: Image.asset('assets/icons/steps/step1_icon.png', fit: BoxFit.contain),
                      ),

                      SizedBox(width: 15.w),

                      Text('Crea una cuenta', style: AppTextStyles.heading2),
                    ],
                  ),
                  SizedBox(height: 8.h),
                  Text(
                    'Introduce tu correo y contraseña. Si la olvidas, debes usar la opción "Olvidé mi contraseña".',
                    style: AppTextStyles.bodyMedium,
                  ),
                  SizedBox(height: 32.h),

                  CustomInputField(
                    label: 'Correo',
                    controller: _emailController,
                    hintText: 'Escribe tu correo',
                    keyboardType: TextInputType.emailAddress,
                    textInputAction: TextInputAction.next,
                    validator: (value) {
                      if (value == null || value.isEmpty) {
                        return 'Por favor ingresa tu correo';
                      }
                      if (!value.contains('@')) {
                        return 'Por favor ingresa un correo válido';
                      }
                      return null;
                    },
                  ),

                  SizedBox(height: AppSpacing.xl),

                  CustomInputField(
                    label: 'Contraseña',
                    controller: _passwordController,
                    hintText: 'Crea una contraseña segura',
                    obscureText: true,
                    textInputAction: TextInputAction.next,
                    validator: (value) {
                      if (value == null || value.isEmpty) {
                        return 'Por favor ingresa tu contraseña';
                      }
                      if (value.length < 6) {
                        return 'La contraseña debe tener al menos 6 caracteres';
                      }
                      return null;
                    },
                  ),

                  SizedBox(height: 20.h),

                  CustomInputField(
                    label: 'Confirmar contraseña',
                    controller: _confirmPasswordController,
                    hintText: 'Confirma tu contraseña',
                    obscureText: true,
                    textInputAction: TextInputAction.done,
                    validator: (value) {
                      if (value == null || value.isEmpty) {
                        return 'Por favor confirma tu contraseña';
                      }
                      if (value != _passwordController.text) {
                        return 'Las contraseñas no coinciden';
                      }
                      return null;
                    },
                    onFieldSubmitted: (_) => _handleNext(),
                  ),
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
}
