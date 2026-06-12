import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../../config/app_colors.dart';
import '../../config/app_text_styles.dart';
import '../../config/app_spacing.dart';
import '../../models/user.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/common/custom_input_field.dart';
import '../../widgets/common/gradient_button.dart';

/// Pantalla de información bancaria accesible desde Perfil.
/// Reutiliza el formulario de Step4BankCard permitiendo ver y editar los datos.
class BankCardScreen extends StatefulWidget {
  const BankCardScreen({super.key});

  @override
  State<BankCardScreen> createState() => _BankCardScreenState();
}

class _BankCardScreenState extends State<BankCardScreen> {
  final _formKey = GlobalKey<FormState>();
  final _holderNameController = TextEditingController();
  final _cardNumberController = TextEditingController();
  final _bankNameController = TextEditingController();

  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    // Pre-llenar con datos existentes
    final bankCard = context.read<AuthProvider>().appUser?.bankCard;
    if (bankCard != null) {
      _holderNameController.text = bankCard.holderName;
      _cardNumberController.text = bankCard.cardNumber;
      _bankNameController.text = bankCard.bankName;
    }
  }

  @override
  void dispose() {
    _holderNameController.dispose();
    _cardNumberController.dispose();
    _bankNameController.dispose();
    super.dispose();
  }

  Future<void> _handleSave() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isSaving = true);

    final authProvider = context.read<AuthProvider>();
    final existing = authProvider.appUser?.bankCard;

    final bankCard = BankCard(
      holderName: _holderNameController.text.trim(),
      cardNumber: _cardNumberController.text.trim(),
      bankName: _bankNameController.text.trim(),
      signatureUrl: existing?.signatureUrl,
    );

    final success = await authProvider.updateUserProfile({'bankCard': bankCard.toMap()});

    if (!mounted) return;
    setState(() => _isSaving = false);

    if (success) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Información bancaria actualizada'), backgroundColor: AppColors.primaryGreen),
      );
      context.pop();
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(authProvider.errorMessage ?? 'Error al guardar'), backgroundColor: AppColors.errorRed),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.backgroundWhite,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
        toolbarHeight: 74.h,
        leadingWidth: AppSpacing.pagePaddingHorizontal + 50.w,
        titleSpacing: 0,
        leading: Align(
          alignment: Alignment.centerLeft,
          child: Padding(
            padding: EdgeInsets.only(left: 20.w),
            child: IconButton(
              icon: Icon(Icons.arrow_back, color: AppColors.textPrimary),
              onPressed: () => context.pop(),
              splashRadius: 24.r,
            ),
          ),
        ),
        title: Text('Tarjeta bancaria'),
        titleTextStyle: AppTextStyles.appBarTitle.copyWith(fontFamily: 'Inter', fontSize: 18.sp),
        shape: Border(
          bottom: BorderSide(color: AppColors.textHint, width: .5.w),
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: EdgeInsets.symmetric(horizontal: AppSpacing.pagePaddingHorizontal),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(height: AppSpacing.pagePaddingVertical),

                    // Título con icono
                    Row(
                      children: [
                        SizedBox(
                          width: 30.w,
                          height: 30.h,
                          child: Image.asset('assets/icons/steps/step4_icon.png', fit: BoxFit.contain),
                        ),
                        SizedBox(width: 15.w),
                        Text('Tarjeta bancaria', style: AppTextStyles.heading2),
                      ],
                    ),

                    SizedBox(height: AppSpacing.xs),

                    Text(
                      'Agrega tu tarjeta a donde te depositaremos el pago de entregas. Datos meramente informativos, no se le realizará ningún cargo.',
                      style: AppTextStyles.bodyMedium.copyWith(color: AppColors.textPrimary),
                    ),

                    SizedBox(height: AppSpacing.xl),

                    CustomInputField(
                      label: 'Nombre del titular',
                      controller: _holderNameController,
                      hintText: 'Escribe el nombre completo del titular',
                      textInputAction: TextInputAction.next,
                      validator: (value) {
                        if (value == null || value.isEmpty) return 'Por favor ingresa el nombre del titular';
                        return null;
                      },
                    ),

                    SizedBox(height: AppSpacing.xl),

                    CustomInputField(
                      label: 'Número de tarjeta',
                      controller: _cardNumberController,
                      hintText: '0000 0000 0000 0000',
                      keyboardType: TextInputType.number,
                      textInputAction: TextInputAction.next,
                      validator: (value) {
                        if (value == null || value.isEmpty) return 'Por favor ingresa el número';
                        return null;
                      },
                    ),

                    SizedBox(height: AppSpacing.xl),

                    CustomInputField(
                      label: 'Banco',
                      controller: _bankNameController,
                      hintText: 'Nombre del banco',
                      textInputAction: TextInputAction.done,
                      validator: (value) {
                        if (value == null || value.isEmpty) return 'Por favor ingresa el banco';
                        return null;
                      },
                      onFieldSubmitted: (_) => _handleSave(),
                    ),

                    SizedBox(height: AppSpacing.xxxl),
                  ],
                ),
              ),
            ),
          ),

          Padding(
            padding: AppSpacing.pagePadding,
            child: GradientButton(
              text: 'Guardar cambios',
              onPressed: _isSaving ? null : _handleSave,
              isLoading: _isSaving,
            ),
          ),
        ],
      ),
    );
  }
}
