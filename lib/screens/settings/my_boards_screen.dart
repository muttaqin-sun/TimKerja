import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';
import '../../data/app_data.dart';
import '../board_screen.dart';
import '../board_settings/board_settings_screen.dart';

class MyBoardsScreen extends StatefulWidget {
  const MyBoardsScreen({super.key});

  @override
  State<MyBoardsScreen> createState() => _MyBoardsScreenState();
}

class _MyBoardsScreenState extends State<MyBoardsScreen> {
  String _selectedFilter = 'Semua';
  bool _isProcessing = false;

  String _boardTitle(Map<String, dynamic> board) =>
      board['title']?.toString() ?? 'Untitled';

  void _openBoard(Map<String, dynamic> board) {
    final boardId = board['id']?.toString() ?? '';
    if (boardId.isEmpty) return;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) =>
            BoardScreen(boardId: boardId, boardTitle: _boardTitle(board)),
      ),
    );
  }

  void _openBoardSettings(Map<String, dynamic> board) {
    final boardId = board['id']?.toString() ?? '';
    if (boardId.isEmpty) return;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => BoardSettingsScreen(
          boardId: boardId,
          boardTitle: _boardTitle(board),
        ),
      ),
    );
  }

  void _showBoardActions(Map<String, dynamic> board) {
    final boardId = board['id']?.toString() ?? '';
    final title = _boardTitle(board);
    final bool isManager = AppDataController.instance.canManageBoard(boardId);

    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.border,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(height: 16),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Text(
                    title,
                    style: AppTextStyles.cardTitle.copyWith(fontSize: 16),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                  ),
                ),
                const SizedBox(height: 8),
                ListTile(
                  leading: Icon(
                    Icons.settings_outlined,
                    color: AppColors.textPrimary,
                  ),
                  title: Text(
                    'Pengaturan Board',
                    style: AppTextStyles.inputText,
                  ),
                  onTap: () {
                    Navigator.pop(sheetContext);
                    _openBoardSettings(board);
                  },
                ),
                if (isManager)
                  ListTile(
                    leading: const Icon(
                      Icons.archive_outlined,
                      color: AppColors.primary,
                    ),
                    title: Text(
                      'Arsipkan Board',
                      style: AppTextStyles.inputText,
                    ),
                    onTap: () {
                      Navigator.pop(sheetContext);
                      _archiveBoard(board);
                    },
                  )
                else
                  ListTile(
                    leading: const Icon(
                      Icons.logout_rounded,
                      color: AppColors.primary,
                    ),
                    title: Text(
                      'Keluar dari Board',
                      style: AppTextStyles.inputText,
                    ),
                    onTap: () {
                      Navigator.pop(sheetContext);
                      _leaveBoard(board);
                    },
                  ),
                if (isManager)
                  ListTile(
                    leading: const Icon(
                      Icons.delete_outline_rounded,
                      color: AppColors.error,
                    ),
                    title: Text(
                      'Hapus Board',
                      style: AppTextStyles.inputText.copyWith(
                        color: AppColors.error,
                      ),
                    ),
                    onTap: () {
                      Navigator.pop(sheetContext);
                      _deleteBoard(board);
                    },
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _archiveBoard(Map<String, dynamic> board) async {
    final boardId = board['id']?.toString() ?? '';
    final title = _boardTitle(board);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        shape: const RoundedRectangleBorder(borderRadius: AppRadius.roundedLg),
        title: Text(
          'Arsipkan Board?',
          style: AppTextStyles.screenTitle.copyWith(fontSize: 18),
        ),
        content: Text(
          'Board "$title" akan ditandai sebagai arsip dan diubah menjadi Private.',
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
            child: const Text('Arsipkan'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _isProcessing = true);
    try {
      final ok = await AppDataController.instance.archiveBoard(boardId);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            ok
                ? 'Board "$title" berhasil diarsipkan'
                : 'Gagal mengarsipkan board',
          ),
          backgroundColor: ok ? AppColors.primary : AppColors.error,
        ),
      );
    } finally {
      if (mounted) setState(() => _isProcessing = false);
    }
  }

  Future<void> _leaveBoard(Map<String, dynamic> board) async {
    final boardId = board['id']?.toString() ?? '';
    final title = _boardTitle(board);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        shape: const RoundedRectangleBorder(borderRadius: AppRadius.roundedLg),
        title: Text(
          'Keluar dari Board?',
          style: AppTextStyles.screenTitle.copyWith(fontSize: 18),
        ),
        content: Text(
          'Anda akan keluar dari board "$title" dan tidak lagi menerima notifikasi darinya.',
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
            child: const Text('Keluar'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _isProcessing = true);
    try {
      final ok = await AppDataController.instance.leaveBoard(boardId);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            ok
                ? 'Anda telah keluar dari board "$title"'
                : 'Gagal keluar dari board',
          ),
          backgroundColor: ok ? AppColors.primary : AppColors.error,
        ),
      );
    } finally {
      if (mounted) setState(() => _isProcessing = false);
    }
  }

  Future<void> _deleteBoard(Map<String, dynamic> board) async {
    final boardId = board['id']?.toString() ?? '';
    final title = _boardTitle(board);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        shape: const RoundedRectangleBorder(borderRadius: AppRadius.roundedLg),
        title: Text(
          'Hapus Board?',
          style: AppTextStyles.screenTitle.copyWith(
            fontSize: 18,
            color: AppColors.error,
          ),
        ),
        content: Text(
          'Seluruh list dan task di dalam board "$title" akan dihapus permanen.',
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
              backgroundColor: AppColors.error,
              foregroundColor: Colors.white,
            ),
            child: const Text('Hapus Permanen'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _isProcessing = true);
    try {
      final ok = await AppDataController.instance.deleteBoard(boardId);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            ok
                ? 'Board "$title" berhasil dihapus permanen'
                : 'Gagal menghapus board',
          ),
          backgroundColor: ok ? AppColors.primary : AppColors.error,
        ),
      );
    } finally {
      if (mounted) setState(() => _isProcessing = false);
    }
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
          'My Boards',
          style: AppTextStyles.cardTitle.copyWith(fontSize: 18),
        ),
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: IconThemeData(color: AppColors.textPrimary),
      ),
      body: Stack(
        children: [
          ListenableBuilder(
            listenable: AppDataController.instance,
            builder: (context, _) {
              List<Map<String, dynamic>> displayBoards = List.from(
                AppDataController.instance.boards,
              );

              final String currentUserId =
                  AppDataController.instance.currentUserProfile['id']
                      ?.toString() ??
                  '';

              if (_selectedFilter == 'Dibuat oleh Saya') {
                displayBoards = displayBoards
                    .where((b) => b['created_by']?.toString() == currentUserId)
                    .toList();
              } else if (_selectedFilter == 'Diikuti') {
                displayBoards = displayBoards
                    .where((b) => b['created_by']?.toString() != currentUserId)
                    .toList();
              }

              return ListView(
                padding: AppSpacing.screenPadding,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      vertical: 20,
                      horizontal: 16,
                    ),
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
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: AppColors.primarySurface,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.business_center_rounded,
                            color: AppColors.primary,
                            size: 28,
                          ),
                        ),
                        const SizedBox(width: 20),
                        Expanded(
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceAround,
                            children: [
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Total Board',
                                    style: AppTextStyles.cardSubtitle,
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    '${AppDataController.instance.boards.length}',
                                    style: AppTextStyles.statNumber,
                                  ),
                                ],
                              ),
                              Container(
                                height: 40,
                                width: 1,
                                color: AppColors.borderLight,
                              ),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Board Aktif',
                                    style: AppTextStyles.cardSubtitle,
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    '${displayBoards.length}',
                                    style: AppTextStyles.statNumber,
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),

                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    physics: const BouncingScrollPhysics(),
                    child: Row(
                      children: [
                        _buildFilterChip('Semua'),
                        _buildFilterChip('Dibuat oleh Saya'),
                        _buildFilterChip('Diikuti'),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),

                  if (displayBoards.isEmpty)
                    Center(
                      child: Padding(
                        padding: const EdgeInsets.only(top: 20),
                        child: Text(
                          'Tidak ada board yang sesuai.',
                          style: AppTextStyles.cardSubtitle,
                        ),
                      ),
                    )
                  else
                    ...displayBoards.map((board) {
                      Color baseColor = AppColors.primary;
                      if (board['color'] != null) {
                        baseColor = board['color'] is Color
                            ? board['color']
                            : Color(board['color']);
                      }

                      // Mengambil array members secara dinamis
                      final members = (board['members'] as List?) ?? [];
                      final bool isOwner =
                          board['created_by']?.toString() == currentUserId;
                      final String privacy =
                          board['privacy']?.toString() ?? 'Private';

                      return _buildBoardListItem(
                        title: board['title'] ?? 'Untitled',
                        subtitle:
                            '${isOwner ? "Owner (Dibuat oleh Anda)" : "Member"} • $privacy',
                        iconBg: baseColor.withOpacity(0.15),
                        iconColor: baseColor,
                        members: members,
                        onTap: () => _openBoard(board),
                        onMoreTap: () => _showBoardActions(board),
                      );
                    }),
                ],
              );
            },
          ),
          if (_isProcessing)
            Positioned.fill(
              child: Container(
                color: Colors.black26,
                child: const Center(
                  child: CircularProgressIndicator(color: AppColors.primary),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildFilterChip(String label) {
    final bool isSelected = _selectedFilter == label;
    return GestureDetector(
      onTap: () {
        setState(() {
          _selectedFilter = label;
        });
      },
      child: Container(
        margin: const EdgeInsets.only(right: 12),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.primary : AppColors.surface,
          borderRadius: AppRadius.roundedPill,
          border: Border.all(
            color: isSelected ? AppColors.primary : AppColors.border,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: isSelected ? Colors.white : AppColors.textSecondary,
            fontSize: 13,
            fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
          ),
        ),
      ),
    );
  }

  Widget _buildBoardListItem({
    required String title,
    required String subtitle,
    required Color iconBg,
    required Color iconColor,
    required List<dynamic> members,
    required VoidCallback onTap,
    required VoidCallback onMoreTap,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: AppRadius.roundedLg,
        border: Border.all(color: AppColors.borderLight, width: 1.2),
        boxShadow: const [AppShadows.subtleBorder],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: AppRadius.roundedLg,
        child: InkWell(
          onTap: onTap,
          borderRadius: AppRadius.roundedLg,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Container(
                  width: 60,
                  height: 60,
                  decoration: BoxDecoration(
                    color: iconBg,
                    borderRadius: AppRadius.roundedSm,
                  ),
                  child: Icon(
                    Icons.landscape_rounded,
                    color: iconColor,
                    size: 30,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              title,
                              style: AppTextStyles.cardTitle.copyWith(
                                fontSize: 15,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          IconButton(
                            tooltip: 'Aksi board',
                            padding: EdgeInsets.zero,
                            visualDensity: VisualDensity.compact,
                            constraints: const BoxConstraints(
                              minWidth: 32,
                              minHeight: 32,
                            ),
                            onPressed: onMoreTap,
                            icon: Icon(
                              Icons.more_horiz_rounded,
                              size: 18,
                              color: AppColors.textMuted,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        style: AppTextStyles.cardSubtitle.copyWith(
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(height: 8),
                      _buildAvatarStack(members),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Icon(
                  Icons.chevron_right_rounded,
                  color: AppColors.textMuted,
                  size: 24,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String _getInitials(String name) {
    if (name.isEmpty) return '?';
    List<String> parts = name.split(' ');
    if (parts.length > 1) {
      return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    }
    return name.substring(0, name.length >= 2 ? 2 : 1).toUpperCase();
  }

  // LOGIKA BARU: Tumpukan avatar otomatis membaca list members
  Widget _buildAvatarStack(List<dynamic> members) {
    if (members.isEmpty)
      return Text(
        'Belum ada anggota',
        style: AppTextStyles.cardSubtitle.copyWith(fontSize: 11),
      );

    const int maxDisplay = 3;
    final int total = members.length;
    final int displayCount = total > maxDisplay ? maxDisplay : total;

    // Hitung lebar dinamis berdasarkan jumlah avatar yang dirender
    final double stackWidth =
        (displayCount * 18.0) + (total > maxDisplay ? 24.0 : 8.0);

    return SizedBox(
      width: stackWidth,
      height: 24,
      child: Stack(
        children: [
          for (int i = 0; i < displayCount; i++)
            Positioned(
              left: i * 16.0,
              child: Container(
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Color(members[i]['color']).withOpacity(0.85),
                  border: Border.all(color: AppColors.surface, width: 2),
                ),
                child: Center(
                  child: Text(
                    _getInitials(members[i]['name']),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 9,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
            ),
          if (total > maxDisplay)
            Positioned(
              left: displayCount * 16.0,
              child: Container(
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppColors.surfaceMuted,
                  border: Border.all(color: AppColors.surface, width: 2),
                ),
                child: Center(
                  child: Text(
                    '+${total - maxDisplay}',
                    style: AppTextStyles.cardSubtitle.copyWith(
                      fontSize: 9,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
