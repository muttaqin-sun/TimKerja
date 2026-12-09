import 'package:flutter/material.dart';

import '../../data/app_data.dart';
import '../../services/support_service.dart';
import '../../theme/app_theme.dart';

/// Form "Hubungi Kami" yang mengirim tiket ke tabel `support_tickets`.
class ContactSupportScreen extends StatefulWidget {
  const ContactSupportScreen({super.key, this.sender});

  /// Dapat diganti saat pengujian agar tidak memanggil jaringan.
  final SupportTicketSender? sender;

  @override
  State<ContactSupportScreen> createState() => _ContactSupportScreenState();
}

class _ContactSupportScreenState extends State<ContactSupportScreen> {
  static const List<String> _categories = [
    'Pertanyaan umum',
    'Akun & login',
    'Board & undangan',
    'Saran fitur',
    'Lainnya',
  ];

  final _formKey = GlobalKey<FormState>();
  final _subjectController = TextEditingController();
  final _messageController = TextEditingController();

  String _category = _categories.first;
  bool _isSubmitting = false;
  bool _isSent = false;

  SupportTicketSender get _sender =>
      widget.sender ?? SupportService.submitTicket;

  String get _accountEmail {
    final profile = AppDataController.instance.currentUserProfile;
    final email = (profile['email'] ?? '').toString().trim();
    return email.contains('@') ? email : 'email akun Anda';
  }

  @override
  void dispose() {
    _subjectController.dispose();
    _messageController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    if (!(_formKey.currentState?.validate() ?? false)) return;

    setState(() => _isSubmitting = true);
    final sent = await _sender(
      SupportTicketDraft(
        type: 'contact',
        category: _category,
        subject: _subjectController.text,
        message: _messageController.text,
      ),
    );
    if (!mounted) return;

    setState(() {
      _isSubmitting = false;
      _isSent = sent;
    });

    if (!sent) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Pesan gagal dikirim. Periksa koneksi Anda lalu coba lagi.',
          ),
          backgroundColor: AppColors.error,
        ),
      );
    }
  }

  void _sendAnother() {
    setState(() {
      _isSent = false;
      _subjectController.clear();
      _messageController.clear();
      _category = _categories.first;
    });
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
          'Hubungi Kami',
          style: AppTextStyles.cardTitle.copyWith(fontSize: 18),
        ),
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: IconThemeData(color: AppColors.textPrimary),
      ),
      body: SafeArea(
        top: false,
        child: _isSent ? _buildSuccessView() : _buildForm(),
      ),
    );
  }

  Widget _buildForm() {
    return Form(
      key: _formKey,
      child: ListView(
        padding: AppSpacing.screenPadding,
        children: [
          _buildIntroCard(),
          const SizedBox(height: 20),
          Text('Kategori', style: AppTextStyles.inputLabel),
          const SizedBox(height: 8),
          _buildCategoryDropdown(),
          const SizedBox(height: 16),
          Text('Judul Pesan', style: AppTextStyles.inputLabel),
          const SizedBox(height: 8),
          TextFormField(
            controller: _subjectController,
            textInputAction: TextInputAction.next,
            maxLength: 120,
            style: AppTextStyles.inputText,
            decoration: const InputDecoration(
              hintText: 'Contoh: Kendala masuk ke akun',
              counterText: '',
            ),
            validator: (value) {
              if ((value ?? '').trim().isEmpty) {
                return 'Judul pesan wajib diisi.';
              }
              return null;
            },
          ),
          const SizedBox(height: 16),
          Text('Pesan', style: AppTextStyles.inputLabel),
          const SizedBox(height: 8),
          TextFormField(
            controller: _messageController,
            minLines: 5,
            maxLines: 8,
            keyboardType: TextInputType.multiline,
            textInputAction: TextInputAction.newline,
            style: AppTextStyles.inputText,
            decoration: const InputDecoration(
              hintText: 'Tuliskan pertanyaan atau kebutuhan Anda...',
              alignLabelWithHint: true,
            ),
            validator: (value) {
              final text = (value ?? '').trim();
              if (text.isEmpty) {
                return 'Pesan wajib diisi.';
              }
              if (text.length < 10) {
                return 'Tuliskan pesan minimal 10 karakter.';
              }
              return null;
            },
          ),
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: _isSubmitting ? null : _submit,
              child: _isSubmitting
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.4,
                        color: Colors.white,
                      ),
                    )
                  : const Text('Kirim Pesan'),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'Kami akan membalas melalui $_accountEmail.',
            textAlign: TextAlign.center,
            style: AppTextStyles.cardSubtitle.copyWith(fontSize: 12),
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  Widget _buildIntroCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.primarySurface,
        borderRadius: AppRadius.roundedLg,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.chat_bubble_outline_rounded,
            color: AppColors.primary,
            size: 24,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Ada yang bisa kami bantu?',
                  style: AppTextStyles.cardTitle.copyWith(fontSize: 14),
                ),
                const SizedBox(height: 4),
                Text(
                  'Tuliskan pertanyaan Anda dengan jelas. Tim dukungan akan '
                  'menindaklanjuti secepatnya.',
                  style: AppTextStyles.cardSubtitle.copyWith(
                    fontSize: 12,
                    height: 1.5,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCategoryDropdown() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: AppRadius.roundedMd,
        border: Border.all(color: AppColors.borderLight, width: 1.2),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: _category,
          isExpanded: true,
          borderRadius: AppRadius.roundedMd,
          dropdownColor: AppColors.surface,
          style: AppTextStyles.inputText,
          icon: Icon(
            Icons.keyboard_arrow_down_rounded,
            color: AppColors.textMuted,
          ),
          items: [
            for (final category in _categories)
              DropdownMenuItem(value: category, child: Text(category)),
          ],
          onChanged: (value) {
            if (value == null) return;
            setState(() => _category = value);
          },
        ),
      ),
    );
  }

  Widget _buildSuccessView() {
    return Center(
      child: SingleChildScrollView(
        padding: AppSpacing.screenPadding,
        child: Column(
          children: [
            Container(
              width: 88,
              height: 88,
              decoration: BoxDecoration(
                color: AppColors.primarySurface,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.mark_email_read_rounded,
                color: AppColors.primary,
                size: 44,
              ),
            ),
            const SizedBox(height: 20),
            Text(
              'Pesan terkirim!',
              style: AppTextStyles.screenTitle.copyWith(fontSize: 20),
            ),
            const SizedBox(height: 10),
            Text(
              'Terima kasih, pesan Anda sudah kami terima. Tim dukungan akan '
              'membalas melalui $_accountEmail.',
              textAlign: TextAlign.center,
              style: AppTextStyles.cardSubtitle.copyWith(height: 1.5),
            ),
            const SizedBox(height: 28),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Kembali'),
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton(
                onPressed: _sendAnother,
                child: const Text('Kirim Pesan Lain'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
