import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';
import 'contact_support_screen.dart';
import 'faq_screen.dart';
import 'report_problem_screen.dart';

class HelpSupportScreen extends StatelessWidget {
  const HelpSupportScreen({super.key});

  void _open(BuildContext context, Widget screen) {
    Navigator.push(context, MaterialPageRoute(builder: (_) => screen));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'Help & Support',
          style: AppTextStyles.cardTitle.copyWith(fontSize: 18),
        ),
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: IconThemeData(color: AppColors.textPrimary),
      ),
      body: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: AppSpacing.screenPadding,
          child: Column(
            children: [
              const SizedBox(height: 20),
              // Illustration
              Center(
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Container(
                      width: 120,
                      height: 120,
                      decoration: BoxDecoration(
                        color: AppColors.primarySurface,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const Icon(
                      Icons.support_agent_rounded,
                      size: 80,
                      color: AppColors.primary,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              Text(
                'Ada yang bisa kami bantu?',
                style: AppTextStyles.screenTitle.copyWith(fontSize: 20),
              ),
              const SizedBox(height: 12),
              Text(
                'Temukan jawaban dari pertanyaan umum atau hubungi tim dukungan kami jika membutuhkan bantuan lebih lanjut.',
                textAlign: TextAlign.center,
                style: AppTextStyles.cardSubtitle.copyWith(height: 1.5),
              ),
              const SizedBox(height: 40),

              _buildMenuItem(
                context,
                icon: Icons.menu_book_rounded,
                title: 'FAQ',
                subtitle: 'Pertanyaan yang sering diajukan',
                onTap: () => _open(context, const FaqScreen()),
              ),
              _buildMenuItem(
                context,
                icon: Icons.chat_rounded,
                title: 'Hubungi Kami',
                subtitle: 'Kirim laporan atau pertanyaan',
                onTap: () => _open(context, const ContactSupportScreen()),
              ),
              _buildMenuItem(
                context,
                icon: Icons.bug_report_rounded,
                title: 'Laporkan Masalah',
                subtitle: 'Beri tahu kami jika ada bug',
                onTap: () => _open(context, const ReportProblemScreen()),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMenuItem(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: AppRadius.roundedLg,
        border: Border.all(color: AppColors.borderLight, width: 1.2),
        boxShadow: const [AppShadows.subtleBorder],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppColors.primarySurface,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(icon, color: AppColors.primary, size: 24),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: AppTextStyles.cardTitle.copyWith(fontSize: 15),
                      ),
                      const SizedBox(height: 2),
                      Text(subtitle, style: AppTextStyles.cardSubtitle),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right_rounded, color: AppColors.textMuted),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
