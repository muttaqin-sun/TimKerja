import 'package:flutter/material.dart';

import '../../../../data/app_data.dart';
import '../../../../main.dart';
import '../../../../theme/app_theme.dart';

class GeneralTab extends StatefulWidget {
  final String boardId;
  final bool isManager;

  const GeneralTab({super.key, required this.boardId, required this.isManager});

  @override
  State<GeneralTab> createState() => _GeneralTabState();
}

class _GeneralTabState extends State<GeneralTab> {
  bool _isProcessing = false;

  String _permissionLabel(bool allowed) =>
      allowed ? 'Semua anggota' : 'Hanya admin & pengelola';

  Future<void> _updateMemberPermission(
    String key,
    String title,
    bool allowed,
  ) async {
    setState(() => _isProcessing = true);
    final ok = await AppDataController.instance.updateBoardMemberPermission(
      widget.boardId,
      key,
      allowed,
    );
    if (!mounted) return;
    setState(() => _isProcessing = false);

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? '$title diperbarui ke "${_permissionLabel(allowed)}"'
              : 'Gagal menyimpan izin "$title". Pastikan Anda pengelola board dan migrasi database sudah dijalankan.',
        ),
        backgroundColor: ok ? AppColors.primary : AppColors.error,
      ),
    );
  }

  Future<void> _updateBoardField(
    Map<String, dynamic> dbPayload, {
    String? title,
    String? desc,
    String? privacy,
  }) async {
    setState(() => _isProcessing = true);
    try {
      await supabase.from('boards').update(dbPayload).eq('id', widget.boardId);

      AppDataController.instance.updateBoardDetails(
        widget.boardId,
        title: title,
        desc: desc,
        privacy: privacy,
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Perubahan board berhasil disimpan'),
            backgroundColor: AppColors.primary,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Gagal menyimpan perubahan: $e'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isProcessing = false);
    }
  }

  void _showEditBoardInfoDialog(String currentTitle, String currentDesc) {
    if (!widget.isManager) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Hanya Owner/Manager board yang dapat mengubah informasi board.',
          ),
        ),
      );
      return;
    }

    final titleCtrl = TextEditingController(text: currentTitle);
    final descCtrl = TextEditingController(text: currentDesc);

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        shape: RoundedRectangleBorder(borderRadius: AppRadius.roundedLg),
        title: Text(
          'Edit Informasi Board',
          style: AppTextStyles.screenTitle.copyWith(fontSize: 18),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: titleCtrl,
              style: AppTextStyles.inputText,
              decoration: const InputDecoration(
                labelText: 'Nama Board',
                hintText: 'Masukkan nama board...',
              ),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: descCtrl,
              maxLines: 3,
              style: AppTextStyles.inputText,
              decoration: const InputDecoration(
                labelText: 'Deskripsi',
                hintText: 'Deskripsi singkat tujuan board...',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text('Batal', style: TextStyle(color: AppColors.textMuted)),
          ),
          ElevatedButton(
            onPressed: () async {
              final newTitle = titleCtrl.text.trim();
              final newDesc = descCtrl.text.trim();
              if (newTitle.isEmpty) return;
              Navigator.pop(ctx);
              await _updateBoardField(
                {'title': newTitle, 'description': newDesc},
                title: newTitle,
                desc: newDesc,
              );
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
            ),
            child: const Text('Simpan'),
          ),
        ],
      ),
    );
  }

  void _showVisibilityDialog(String currentPrivacy) {
    showDialog(
      context: context,
      barrierColor: Colors.black.withOpacity(0.55),
      builder: (BuildContext context) {
        return Dialog(
          backgroundColor: AppColors.surface,
          shape: RoundedRectangleBorder(borderRadius: AppRadius.roundedLg),
          child: Padding(
            padding: const EdgeInsets.all(20.0),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Visibilitas Board',
                  style: AppTextStyles.screenTitle.copyWith(fontSize: 18),
                ),
                const SizedBox(height: 16),
                _buildPrivacyOption(
                  title: 'Private',
                  description: 'Hanya anggota yang diundang yang dapat melihat dan mengubah board ini.',
                  icon: Icons.lock_outline_rounded,
                  value: 'Private',
                  currentValue: currentPrivacy,
                ),
                Divider(height: 1, color: AppColors.borderLight),
                _buildPrivacyOption(
                  title: 'Workspace',
                  description: 'Tidak muncul di daftar publik. Siapa pun yang memiliki kode board dapat langsung bergabung sebagai anggota.',
                  icon: Icons.business_rounded,
                  value: 'Workspace',
                  currentValue: currentPrivacy,
                ),
                Divider(height: 1, color: AppColors.borderLight),
                _buildPrivacyOption(
                  title: 'Public',
                  description: 'Tampil di daftar Board Publik. Siapa pun dapat bergabung langsung sebagai anggota.',
                  icon: Icons.public_rounded,
                  value: 'Public',
                  currentValue: currentPrivacy,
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
    required String currentValue,
  }) {
    final isSelected = currentValue == value;
    return InkWell(
      onTap: () async {
        if (!widget.isManager) {
          Navigator.pop(context);
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Hanya Owner/Manager board yang dapat mengubah privasi.',
              ),
            ),
          );
          return;
        }
        Navigator.pop(context);
        await _updateBoardField({'privacy': value}, privacy: value);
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

  void _showPermissionDialog(String key, String title) {
    final permissions = AppDataController.instance.getBoardMemberPermissions(
      widget.boardId,
    );
    final current = permissions[key] ?? false;

    if (!widget.isManager) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '$title diatur ke: ${_permissionLabel(current)} (Hanya Owner/Manager board yang dapat mengubah).',
          ),
        ),
      );
      return;
    }

    const options = [
      {'label': 'Semua anggota', 'value': true},
      {'label': 'Hanya admin & pengelola', 'value': false},
    ];

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        shape: RoundedRectangleBorder(borderRadius: AppRadius.roundedLg),
        title: Text(
          title,
          style: AppTextStyles.screenTitle.copyWith(fontSize: 17),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: options.map((opt) {
            final bool allowed = opt['value'] as bool;
            final String label = opt['label'] as String;
            final selected = allowed == current;
            return ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(
                selected
                    ? Icons.radio_button_checked_rounded
                    : Icons.radio_button_unchecked_rounded,
                color: selected ? AppColors.primary : AppColors.textMuted,
              ),
              title: Text(
                label,
                style: AppTextStyles.cardTitle.copyWith(
                  fontSize: 14,
                  color: selected ? AppColors.primary : AppColors.textPrimary,
                ),
              ),
              onTap: () async {
                Navigator.pop(ctx);
                await _updateMemberPermission(key, title, allowed);
              },
            );
          }).toList(),
        ),
      ),
    );
  }

  Future<void> _duplicateBoard(Map<String, dynamic> board) async {
    if (!widget.isManager) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Hanya Owner/Manager board yang dapat menduplikasi board.',
          ),
        ),
      );
      return;
    }

    setState(() => _isProcessing = true);
    try {
      final userId =
          AppDataController.instance.currentUserProfile['id']?.toString() ?? '';
      final newTitle = '${board['title'] ?? 'Board'} (Salinan)';
      final newCode =
          'BRD-${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}';

      final inserted = await supabase
          .from('boards')
          .insert({
            'title': newTitle,
            'description': board['desc'] ?? '',
            'color': board['color'] ?? 0xFF004D40,
            'privacy': board['privacy'] ?? 'Private',
            'code': newCode,
            'created_by': userId,
          })
          .select()
          .single();

      final newBoardId = inserted['id'].toString();

      if (userId.isNotEmpty) {
        await supabase.from('board_members').insert({
          'board_id': newBoardId,
          'user_id': userId,
          'role': 'Manager',
        });
      }

      final List<String> lists = List<String>.from(board['lists'] ?? []);
      for (int i = 0; i < lists.length; i++) {
        await supabase.from('board_lists').insert({
          'board_id': newBoardId,
          'title': lists[i],
          'position': i,
        });
      }

      if (userId.isNotEmpty) {
        await AppDataController.instance.loadUserBoards(userId);
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Board "$newTitle" berhasil diduplikasi'),
            backgroundColor: AppColors.primary,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Gagal menduplikasi board: $e'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isProcessing = false);
    }
  }

  Future<void> _archiveOrLeaveBoard(Map<String, dynamic> board) async {
    final userId =
        AppDataController.instance.currentUserProfile['id']?.toString() ?? '';
    final String boardTitle = board['title']?.toString() ?? 'Board';

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        shape: RoundedRectangleBorder(borderRadius: AppRadius.roundedLg),
        title: Text(
          widget.isManager ? 'Arsipkan Board?' : 'Keluar dari Board?',
          style: AppTextStyles.screenTitle.copyWith(fontSize: 18),
        ),
        content: Text(
          widget.isManager
              ? 'Board "$boardTitle" akan ditandai sebagai arsip.'
              : 'Anda akan keluar dari board "$boardTitle" dan tidak lagi menerima notifikasi darinya.',
          style: AppTextStyles.cardSubtitle,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text('Batal', style: TextStyle(color: AppColors.textMuted)),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
            ),
            child: Text(widget.isManager ? 'Arsipkan' : 'Keluar'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    setState(() => _isProcessing = true);
    try {
      if (widget.isManager) {
        final archivedTitle = boardTitle.startsWith('[Arsip]')
            ? boardTitle
            : '[Arsip] $boardTitle';
        await _updateBoardField(
          {'title': archivedTitle, 'privacy': 'Private'},
          title: archivedTitle,
          privacy: 'Private',
        );
      } else if (userId.isNotEmpty) {
        await supabase
            .from('board_members')
            .delete()
            .eq('board_id', widget.boardId)
            .eq('user_id', userId);
        await AppDataController.instance.loadUserBoards(userId);
        if (mounted) {
          Navigator.pop(context);
          Navigator.pop(context);
        }
      }
    } finally {
      if (mounted) setState(() => _isProcessing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([
        AppDataController.instance,
        AppThemeController.instance,
      ]),
      builder: (context, _) {
        final board = AppDataController.instance.boards.firstWhere(
          (b) => b['id'].toString() == widget.boardId,
          orElse: () => {
            'title': 'Board Tidak Ditemukan',
            'desc': '',
            'privacy': 'Private',
          },
        );

        final String title = board['title'] ?? 'Untitled Board';
        final String desc = board['desc']?.toString().isNotEmpty == true
            ? board['desc']
            : 'Board untuk mengelola tugas dan kegiatan.';
        final String privacy = board['privacy'] ?? 'Private';
        final int memberCount = (board['members'] as List?)?.length ?? 0;
        final permissions = AppDataController.instance
            .getBoardMemberPermissions(widget.boardId);

        return Stack(
          children: [
            ListView(
              padding: const EdgeInsets.all(20),
              physics: const BouncingScrollPhysics(),
              children: [
                // 1. INFORMASI BOARD
                _buildSectionHeader('Informasi Board'),
                const SizedBox(height: 12),
                InkWell(
                  onTap: () => _showEditBoardInfoDialog(
                    title,
                    board['desc']?.toString() ?? '',
                  ),
                  borderRadius: AppRadius.roundedLg,
                  child: Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: AppRadius.roundedLg,
                      border: Border.all(
                        color: AppColors.borderLight,
                        width: 1.2,
                      ),
                      boxShadow: const [AppShadows.card],
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 64,
                          height: 64,
                          decoration: BoxDecoration(
                            color: AppColors.primary.withOpacity(0.14),
                            borderRadius: AppRadius.roundedMd,
                          ),
                          child: const Center(
                            child: Icon(
                              Icons.dashboard_customize_rounded,
                              color: AppColors.primary,
                              size: 32,
                            ),
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Flexible(
                                    child: Text(
                                      title,
                                      style: AppTextStyles.cardTitle.copyWith(
                                        fontSize: 15,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppColors.primary.withOpacity(
                                        0.14,
                                      ),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Text(
                                      privacy,
                                      style: AppTextStyles.cardSubtitle
                                          .copyWith(
                                            color: AppColors.primary,
                                            fontSize: 10,
                                            fontWeight: FontWeight.bold,
                                          ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Text(
                                desc,
                                style: AppTextStyles.cardSubtitle.copyWith(
                                  fontSize: 11,
                                  height: 1.4,
                                ),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                        Icon(
                          widget.isManager
                              ? Icons.edit_outlined
                              : Icons.chevron_right_rounded,
                          color: AppColors.textMuted,
                          size: 20,
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 24),

                // 2. PENGATURAN AKSES
                _buildSectionHeader(
                  'Pengaturan Akses',
                  trailingIcon: Icons.lock_rounded,
                ),
                const SizedBox(height: 12),
                Container(
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: AppRadius.roundedLg,
                    border: Border.all(
                      color: AppColors.borderLight,
                      width: 1.2,
                    ),
                    boxShadow: const [AppShadows.card],
                  ),
                  child: Column(
                    children: [
                      _buildAccessItem(
                        icon: Icons.visibility_outlined,
                        title: 'Visibilitas Board',
                        subtitle: privacy == 'Private'
                            ? 'Hanya anggota yang diundang'
                            : privacy == 'Workspace'
                            ? 'Gabung via kode (langsung jadi anggota)'
                            : 'Publik (dapat ditemukan & digabung)',
                        onTap: () => _showVisibilityDialog(privacy),
                      ),
                      Divider(height: 1, color: AppColors.borderLight),
                      _buildAccessItem(
                        icon: Icons.add_circle_outline_rounded,
                        title: 'Izin Membuat Card',
                        subtitle: _permissionLabel(
                          permissions['create_card'] ?? true,
                        ),
                        onTap: () => _showPermissionDialog(
                          'create_card',
                          'Izin Membuat Card',
                        ),
                      ),
                      Divider(height: 1, color: AppColors.borderLight),
                      _buildAccessItem(
                        icon: Icons.edit_outlined,
                        title: 'Izin Mengedit Card',
                        subtitle: _permissionLabel(
                          permissions['edit_card'] ?? true,
                        ),
                        onTap: () => _showPermissionDialog(
                          'edit_card',
                          'Izin Mengedit Card',
                        ),
                      ),
                      Divider(height: 1, color: AppColors.borderLight),
                      _buildAccessItem(
                        icon: Icons.delete_outline_rounded,
                        title: 'Izin Menghapus Card',
                        subtitle: _permissionLabel(
                          permissions['delete_card'] ?? false,
                        ),
                        onTap: () => _showPermissionDialog(
                          'delete_card',
                          'Izin Menghapus Card',
                        ),
                      ),
                      Divider(height: 1, color: AppColors.borderLight),
                      _buildAccessItem(
                        icon: Icons.person_add_alt_1_outlined,
                        title: 'Izin Mengundang Anggota',
                        subtitle: _permissionLabel(
                          permissions['invite_member'] ?? false,
                        ),
                        onTap: () => _showPermissionDialog(
                          'invite_member',
                          'Izin Mengundang Anggota',
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 24),

                // 3. PENGELOLAAN BOARD
                _buildSectionHeader('Pengelolaan Board'),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: _buildManagementButton(
                        icon: widget.isManager
                            ? Icons.archive_outlined
                            : Icons.logout_rounded,
                        label: widget.isManager
                            ? 'Arsipkan\nBoard'
                            : 'Keluar\nBoard',
                        color: AppColors.primary,
                        bgColor: AppColors.primary.withOpacity(0.14),
                        onTap: () => _archiveOrLeaveBoard(board),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _buildManagementButton(
                        icon: Icons.content_copy_rounded,
                        label: 'Duplikat\nBoard',
                        color: AppColors.primary,
                        bgColor: AppColors.primary.withOpacity(0.14),
                        onTap: () => _duplicateBoard(board),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _buildManagementButton(
                        icon: Icons.delete_outline_rounded,
                        label: 'Hapus\nBoard',
                        color: AppColors.error,
                        bgColor: AppColors.error.withOpacity(0.14),
                        onTap: widget.isManager
                            ? () => _showDeleteBoardDialog(context, board)
                            : () => ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text(
                                    'Hanya Owner/Manager board yang dapat menghapus.',
                                  ),
                                ),
                              ),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 16),
                // Footer Info Board Dinamis
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.vpn_key_outlined,
                      size: 12,
                      color: AppColors.textMuted,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      'Kode: ${board['code'] ?? '-'}',
                      style: AppTextStyles.cardSubtitle.copyWith(fontSize: 10),
                    ),
                    const SizedBox(width: 12),
                    Container(
                      width: 4,
                      height: 4,
                      decoration: BoxDecoration(
                        color: AppColors.border,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Icon(
                      Icons.groups_outlined,
                      size: 12,
                      color: AppColors.textMuted,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      '$memberCount Anggota Aktif',
                      style: AppTextStyles.cardSubtitle.copyWith(fontSize: 10),
                    ),
                  ],
                ),
                const SizedBox(height: 24),
              ],
            ),
            if (_isProcessing)
              Container(
                color: Colors.black26,
                child: const Center(
                  child: CircularProgressIndicator(color: AppColors.primary),
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _buildSectionHeader(String title, {IconData? trailingIcon}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Row(
          children: [
            Container(
              width: 4,
              height: 16,
              decoration: BoxDecoration(
                color: AppColors.primary,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              title,
              style: AppTextStyles.sectionTitle.copyWith(fontSize: 15),
            ),
          ],
        ),
        if (trailingIcon != null)
          Container(
            padding: const EdgeInsets.all(4),
            decoration: const BoxDecoration(
              color: AppColors.primary,
              shape: BoxShape.circle,
            ),
            child: Icon(trailingIcon, color: Colors.white, size: 12),
          ),
      ],
    );
  }

  Widget _buildAccessItem({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: AppColors.primary.withOpacity(0.14),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: AppColors.primary, size: 20),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: AppTextStyles.cardTitle.copyWith(fontSize: 13),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: AppTextStyles.cardSubtitle.copyWith(fontSize: 11),
                  ),
                ],
              ),
            ),
            Icon(
              Icons.chevron_right_rounded,
              color: AppColors.textMuted,
              size: 20,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildManagementButton({
    required IconData icon,
    required String label,
    required Color color,
    required Color bgColor,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 16),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: AppRadius.roundedLg,
          border: Border.all(color: AppColors.borderLight, width: 1.2),
          boxShadow: const [AppShadows.card],
        ),
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: bgColor,
                borderRadius: AppRadius.roundedMd,
              ),
              child: Icon(icon, color: color, size: 24),
            ),
            const SizedBox(height: 10),
            Text(
              label,
              textAlign: TextAlign.center,
              style: AppTextStyles.cardTitle.copyWith(
                fontSize: 11,
                color: color,
                height: 1.3,
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showDeleteBoardDialog(
    BuildContext context,
    Map<String, dynamic> board,
  ) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        shape: RoundedRectangleBorder(borderRadius: AppRadius.roundedLg),
        title: Text(
          'Hapus Board?',
          style: AppTextStyles.screenTitle.copyWith(
            fontSize: 18,
            color: AppColors.error,
          ),
        ),
        content: Text(
          'Seluruh list dan task di dalam board "${board['title']}" akan dihapus permanen.',
          style: AppTextStyles.cardSubtitle,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text('Batal', style: TextStyle(color: AppColors.textMuted)),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(ctx);
              setState(() => _isProcessing = true);
              try {
                await supabase.from('boards').delete().eq('id', widget.boardId);
                AppDataController.instance.deleteBoard(widget.boardId);
                if (!context.mounted) return;
                Navigator.pop(context);
                Navigator.pop(context);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Board berhasil dihapus permanen'),
                    backgroundColor: AppColors.primary,
                  ),
                );
              } catch (e) {
                if (!context.mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('Gagal menghapus board: $e'),
                    backgroundColor: AppColors.error,
                  ),
                );
              } finally {
                if (mounted) setState(() => _isProcessing = false);
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.error,
              foregroundColor: Colors.white,
            ),
            child: const Text('Hapus Permanen'),
          ),
        ],
      ),
    );
  }
}
