import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../theme/app_theme.dart';
import '../data/app_data.dart';
import '../services/board_service.dart';

class CreateBoardScreen extends StatefulWidget {
  const CreateBoardScreen({super.key});

  @override
  State<CreateBoardScreen> createState() => _CreateBoardScreenState();
}

class _CreateBoardScreenState extends State<CreateBoardScreen> {
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _descController = TextEditingController();
  bool _isCreating = false;

  // State untuk Warna Aksen (0 = upload cover, 1 dst = warna)
  int _selectedColorIndex = 1;

  // Cover image yang dipilih dari galeri
  Uint8List? _coverBytes;
  String _coverExtension = 'jpg';
  bool _isPickingCover = false;

  // State untuk Privasi
  String _selectedPrivacy = 'Private';

  // Daftar warna aksen dinamis (Dievaluasi di dalam build atau lewat getter)
  List<Color> get _accentColors => [
    Colors.transparent, // Index 0 untuk tombol upload image
    AppColors.primary,
    const Color(0xFF0284C7), // Blue
    const Color(0xFF16A34A), // Green
    const Color(0xFF9333EA), // Purple
    const Color(0xFFF59E0B), // Orange
    const Color(0xFFEF4444), // Red
  ];

  @override
  void dispose() {
    _nameController.dispose();
    _descController.dispose();
    super.dispose();
  }

  Future<void> _pickCoverImage() async {
    if (_isPickingCover || _isCreating) return;

    setState(() => _isPickingCover = true);
    try {
      final picked = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        imageQuality: 80,
        maxWidth: 1600,
      );
      if (picked == null) return;

      final bytes = await picked.readAsBytes();
      final parts = picked.name.split('.');
      final extension = parts.length > 1 ? parts.last : 'jpg';

      if (!mounted) return;
      setState(() {
        _coverBytes = bytes;
        _coverExtension = extension;
        _selectedColorIndex = 0;
      });
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Gagal memilih gambar cover. Coba lagi.'),
          backgroundColor: AppColors.error,
        ),
      );
    } finally {
      if (mounted) setState(() => _isPickingCover = false);
    }
  }

  // Method untuk memunculkan Modal Dialog Privasi
  void _showPrivacyDialog() {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return Dialog(
          backgroundColor: AppColors.surface, // Dinamis Light/Dark
          shape: RoundedRectangleBorder(borderRadius: AppRadius.roundedLg),
          child: Padding(
            padding: const EdgeInsets.all(20.0),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Pilih Tingkat Akses',
                  style: AppTextStyles.screenTitle.copyWith(fontSize: 18),
                ),
                const SizedBox(height: 16),
                _buildPrivacyOption(
                  title: 'Private',
                  description: 'Hanya anggota yang diundang yang dapat melihat dan mengubah board ini.',
                  icon: Icons.lock_outline_rounded,
                  value: 'Private',
                ),
                const Divider(height: 1), // Divider otomatis ngikut AppTheme
                _buildPrivacyOption(
                  title: 'Workspace',
                  description: 'Tidak muncul di daftar publik. Siapa pun yang memiliki kode board dapat langsung bergabung sebagai anggota.',
                  icon: Icons.business_rounded,
                  value: 'Workspace',
                ),
                const Divider(height: 1),
                _buildPrivacyOption(
                  title: 'Public',
                  description: 'Tampil di daftar Board Publik. Siapa pun dapat bergabung langsung sebagai anggota.',
                  icon: Icons.public_rounded,
                  value: 'Public',
                ),
                const SizedBox(height: 16),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: Text(
                      'Tutup',
                      style: TextStyle(
                        color: AppColors.textMuted,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildPrivacyOption({
    required String title,
    required String description,
    required IconData icon,
    required String value,
  }) {
    final isSelected = _selectedPrivacy == value;

    return InkWell(
      onTap: () {
        setState(() {
          _selectedPrivacy = value;
        });
        Navigator.pop(context); // Tutup dialog setelah memilih
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12.0),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              icon,
              color: isSelected ? AppColors.primary : AppColors.textMuted,
              size: 24,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: AppTextStyles.cardTitle.copyWith(
                      color: isSelected
                          ? AppColors.primary
                          : AppColors.textPrimary,
                      fontSize: 15,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    description,
                    style: AppTextStyles.cardSubtitle.copyWith(
                      fontSize: 12,
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
            if (isSelected)
              const Padding(
                padding: EdgeInsets.only(left: 8.0),
                child: Icon(
                  Icons.check_circle_rounded,
                  color: AppColors.primary,
                  size: 20,
                ),
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        leading: IconButton(
          icon: Icon(Icons.close_rounded, color: AppColors.textPrimary),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'Buat Board Baru',
          style: AppTextStyles.screenTitle.copyWith(fontSize: 18),
        ),
        centerTitle: true,
        elevation: 0,
        backgroundColor: Colors.transparent,
      ),
      body: SingleChildScrollView(
        padding: AppSpacing.screenPadding,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 1. Nama Board
            Text('Nama Board', style: AppTextStyles.inputLabel),
            const SizedBox(height: 8),
            TextField(
              controller: _nameController,
              style: AppTextStyles.inputText,
              decoration: const InputDecoration(
                hintText: 'Misal: Project Backend, Kuliah SI',
              ),
            ),
            const SizedBox(height: 24),

            // 2. Deskripsi
            Text('Deskripsi Singkat', style: AppTextStyles.inputLabel),
            const SizedBox(height: 8),
            TextField(
              controller: _descController,
              maxLines: 3,
              style: AppTextStyles.inputText,
              decoration: const InputDecoration(
                hintText: 'Tulis tujuan atau catatan singkat board ini...',
              ),
            ),
            const SizedBox(height: 24),

            // 3. Warna Aksen & Cover Image
            Text('Warna Aksen / Cover', style: AppTextStyles.inputLabel),
            const SizedBox(height: 12),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              child: Row(
                children: List.generate(_accentColors.length, (index) {
                  final isSelected = _selectedColorIndex == index;
                  final isImageUpload = index == 0;

                  return GestureDetector(
                    onTap: () {
                      if (isImageUpload) {
                        _pickCoverImage();
                        return;
                      }
                      setState(() {
                        _selectedColorIndex = index;
                      });
                    },
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      margin: const EdgeInsets.only(right: 12),
                      width: 46,
                      height: 46,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: isImageUpload
                            ? AppColors.surfaceMuted
                            : _accentColors[index],
                        border: Border.all(
                          color: isSelected
                              ? AppColors.primary
                              : AppColors.borderLight,
                          width: isSelected ? 2.5 : 1,
                        ),
                      ),
                      child: isImageUpload
                          ? ClipOval(
                              child: _coverBytes != null
                                  ? Stack(
                                      fit: StackFit.expand,
                                      children: [
                                        Image.memory(
                                          _coverBytes!,
                                          fit: BoxFit.cover,
                                        ),
                                        Container(
                                          color: const Color(0x33000000),
                                        ),
                                        const Icon(
                                          Icons.edit_rounded,
                                          color: Colors.white,
                                          size: 18,
                                        ),
                                      ],
                                    )
                                  : _isPickingCover
                                  ? const Padding(
                                      padding: EdgeInsets.all(13),
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    )
                                  : Icon(
                                      Icons.add_photo_alternate_rounded,
                                      color: isSelected
                                          ? AppColors.primary
                                          : AppColors.textMuted,
                                      size: 20,
                                    ),
                            )
                          : (isSelected
                                ? const Icon(
                                    Icons.check,
                                    color: Colors.white,
                                    size: 20,
                                  )
                                : null),
                    ),
                  );
                }),
              ),
            ),
            const SizedBox(height: 24),

            // 4. Tingkat Privasi (Menampilkan Modal Dialog saat di-tap)
            Text('Tingkat Privasi / Akses', style: AppTextStyles.inputLabel),
            const SizedBox(height: 8),
            InkWell(
              onTap: _showPrivacyDialog,
              borderRadius: AppRadius.roundedMd,
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: AppRadius.roundedMd,
                  border: Border.all(color: AppColors.borderLight, width: 1.2),
                ),
                child: Row(
                  children: [
                    Icon(
                      _selectedPrivacy == 'Private'
                          ? Icons.lock_outline_rounded
                          : _selectedPrivacy == 'Workspace'
                          ? Icons.business_rounded
                          : Icons.public_rounded,
                      color: AppColors.primary,
                      size: 24,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _selectedPrivacy,
                            style: AppTextStyles.cardTitle.copyWith(
                              fontSize: 15,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Ketuk untuk mengubah hak akses',
                            style: AppTextStyles.cardSubtitle.copyWith(
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Icon(
                      Icons.chevron_right_rounded,
                      color: AppColors.textMuted,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 40),

            // 5. Tombol Submit (Disesuaikan Warnanya)
            ElevatedButton(
              onPressed: _isCreating
                  ? null
                  : () async {
                      final title = _nameController.text.trim();
                      if (title.isEmpty) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Nama Board wajib diisi!'),
                            backgroundColor: AppColors.error,
                          ),
                        );
                        return;
                      }

                      setState(() => _isCreating = true);

                      String? coverUrl;
                      var coverFailed = false;
                      if (_coverBytes != null) {
                        final userId =
                            AppDataController.instance.currentUserProfile['id']
                                ?.toString() ??
                            '';
                        coverUrl = await BoardService.uploadBoardCover(
                          userId: userId,
                          bytes: _coverBytes!,
                          extension: _coverExtension,
                        );
                        coverFailed = coverUrl == null;
                      }

                      final success = await AppDataController.instance.addBoard(
                        title,
                        _descController.text.trim(),
                        _selectedColorIndex == 0
                            ? AppColors.primary
                            : _accentColors[_selectedColorIndex],
                        _selectedPrivacy,
                        coverUrl: coverUrl,
                      );

                      if (!mounted || !context.mounted) return;
                      setState(() => _isCreating = false);

                      final messenger = ScaffoldMessenger.of(context);
                      if (success) {
                        Navigator.pop(context);
                        messenger.showSnackBar(
                          SnackBar(
                            content: Text(
                              coverFailed
                                  ? 'Board berhasil dibuat, tetapi cover gagal diunggah.'
                                  : 'Board berhasil dibuat!',
                            ),
                            backgroundColor: coverFailed
                                ? AppColors.warning
                                : AppColors.primary,
                          ),
                        );
                      } else {
                        messenger.showSnackBar(
                          const SnackBar(
                            content: Text(
                              'Gagal membuat board. Periksa koneksi internet Anda.',
                            ),
                            backgroundColor: AppColors.error,
                          ),
                        );
                      }
                    },
              child: _isCreating
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        color: Colors.white,
                        strokeWidth: 2.5,
                      ),
                    )
                  : const Text('Buat Board'),
            ),
          ],
        ),
      ),
    );
  }
}
