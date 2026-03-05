import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:provider/provider.dart';
import '../../config/app_colors.dart';
import '../../config/app_spacing.dart';
import '../../config/app_text_styles.dart';
import '../../providers/faq_provider.dart';
import '../../models/faq_item.dart';

class HelpSupportScreen extends StatefulWidget {
  const HelpSupportScreen({super.key});

  @override
  State<HelpSupportScreen> createState() => _HelpSupportScreenState();
}

class _HelpSupportScreenState extends State<HelpSupportScreen> {
  final TextEditingController _searchController = TextEditingController();
  final Set<String> _expandedFaqIds = {};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<FaqProvider>().loadFaqs();
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _toggleFaq(String faqId) {
    setState(() {
      if (_expandedFaqIds.contains(faqId)) {
        _expandedFaqIds.remove(faqId);
      } else {
        _expandedFaqIds.add(faqId);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final faqProvider = context.watch<FaqProvider>();

    return Scaffold(
      backgroundColor: AppColors.backgroundWhite,
      appBar: AppBar(
        backgroundColor: AppColors.backgroundWhite,
        elevation: 0,
        centerTitle: true,
        title: Text('Ayuda y Soporte'),
        titleTextStyle: AppTextStyles.appBarTitle.copyWith(
          fontFamily: 'Inter',
          fontSize: 18.sp,
          color: const Color(0xFF6D6E71),
        ),
        shape: Border(
          bottom: BorderSide(color: AppColors.dividerGray, width: 1.w),
        ),
        // leadingWidth: AppSpacing.pagePaddingHorizontal + 5.w,
      ),
      body: Container(
        padding: AppSpacing.pagePadding,
        child: Column(
          children: [
            // Buscador
            TextField(
              controller: _searchController,
              onChanged: (value) {
                faqProvider.searchFaqs(value);
              },
              style: AppTextStyles.bodyMedium.copyWith(color: const Color(0xFF171717)),
              decoration: InputDecoration(
                hintText: 'Buscar...',
                hintStyle: AppTextStyles.bodyMedium.copyWith(color: const Color(0xFFADAEBC)),
                prefixIcon: Icon(Icons.search, color: const Color(0xFFADAEBC), size: 20.sp),
                suffixIcon: faqProvider.searchQuery.isNotEmpty
                    ? GestureDetector(
                        onTap: () {
                          _searchController.clear();
                          faqProvider.clearSearch();
                        },
                        child: Icon(Icons.close, color: const Color(0xFFADAEBC), size: 20.sp),
                      )
                    : null,
                border: InputBorder.none,
                contentPadding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 17.h),
              ),
            ),

            SizedBox(height: AppSpacing.xxl),

            // Lista de FAQs
            Expanded(
              child: faqProvider.isLoading
                  ? Center(child: CircularProgressIndicator(color: AppColors.primaryGreen))
                  : faqProvider.faqs.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.help_outline, size: 64.sp, color: const Color(0xFFA3A3A3)),
                          SizedBox(height: 16.h),
                          Text(
                            faqProvider.searchQuery.isEmpty
                                ? 'No hay preguntas disponibles'
                                : 'No se encontraron resultados',
                            style: AppTextStyles.bodyMedium.copyWith(color: const Color(0xFF737373)),
                          ),
                        ],
                      ),
                    )
                  : ListView.separated(
                      itemCount: faqProvider.faqs.length,
                      separatorBuilder: (context, index) => SizedBox(height: 14.h),
                      itemBuilder: (context, index) {
                        final faq = faqProvider.faqs[index];
                        final isExpanded = _expandedFaqIds.contains(faq.id);
                            
                        return _buildFaqCard(faq, isExpanded);
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFaqCard(FaqItem faq, bool isExpanded) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.backgroundWhite,
        borderRadius: BorderRadius.circular(8.r),
        border: Border.all(color: const Color(0xFFE5E7EB), width: 1.w),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0), blurRadius: 4.r, offset: Offset(0, 2.h))],
      ),
      child: Column(
        children: [
          // Pregunta (siempre visible)
          GestureDetector(
            onTap: () => _toggleFaq(faq.id),
            child: Container(
              padding: EdgeInsets.all(16.w),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      faq.question,
                      style: AppTextStyles.bodyLarge.copyWith(
                        fontFamily: 'Inter',
                        color: const Color(0xFF171717),
                      ),
                    ),
                  ),
                  
                  AnimatedRotation(
                    turns: isExpanded ? 0.5 : 0,
                    duration: const Duration(milliseconds: 200),
                    child: Icon(Icons.keyboard_arrow_down, color: const Color(0xFFA3A3A3), size: 24.sp),
                  ),
                ],
              ),
            ),
          ),

          // Respuesta (expandible)
          AnimatedCrossFade(
            firstChild: const SizedBox.shrink(),
            secondChild: Column(
              children: [
                Divider(color: const Color(0xFFE5E7EB), height: 1.h, indent: 0, endIndent: 0),
                Container(
                  width: double.infinity,
                  padding: EdgeInsets.all(16.r),
                  child: Text(
                    faq.answer,
                    style: AppTextStyles.bodyMedium.copyWith(color: AppColors.textSecondary, height: 1.h),
                  ),
                ),
              ],
            ),
            crossFadeState: isExpanded ? CrossFadeState.showSecond : CrossFadeState.showFirst,
            duration: const Duration(milliseconds: 200),
          ),
        ],
      ),
    );
  }
}
