import 'package:flutter/material.dart';

import '../data/app_data.dart';
import '../services/board_service.dart';
import '../theme/app_theme.dart';
import '../widgets/top_decor_blob.dart';
import 'board_screen.dart';
import 'create_board_screen.dart';
import 'task_detail_screen.dart';

class HomeTab extends StatelessWidget {
  HomeTab({super.key});

  void _showJoinOrExploreBoardModal(BuildContext context) {
    final TextEditingController codeCtrl = TextEditingController();
    final myId =
        AppDataController.instance.currentUserProfile['id']?.toString() ?? '';

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        final bottomInset = MediaQuery.of(ctx).viewInsets.bottom;
        final systemNavPadding = MediaQuery.of(ctx).viewPadding.bottom;

        return SafeArea(
          top: false,
          child: DefaultTabController(
            length: 2,
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                20,
                14,
                20,
                bottomInset > 0 ? bottomInset + 16 : systemNavPadding + 20,
              ),
              child: SizedBox(
                height: 390,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        decoration: BoxDecoration(
                          color: AppColors.border,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Gabung ke Board',
                      style: AppTextStyles.screenTitle.copyWith(fontSize: 18),
                    ),
                    const SizedBox(height: 8),
                    TabBar(
                      labelColor: AppColors.primary,
                      unselectedLabelColor: AppColors.textMuted,
                      indicatorColor: AppColors.primary,
                      tabs: const [
                        Tab(text: 'Pakai Kode'),
                        Tab(text: 'Board Publik'),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Expanded(
                      child: TabBarView(
                        children: [
                          // TAB 1: INPUT KODE
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Masukkan kode board. Board Workspace dan Public langsung bergabung sebagai anggota, sedangkan board Private memerlukan persetujuan Owner/Manager.',
                                style: AppTextStyles.cardSubtitle.copyWith(
                                  fontSize: 12,
                                ),
                              ),
                              const SizedBox(height: 14),
                              TextField(
                                controller: codeCtrl,
                                style: AppTextStyles.inputText,
                                textCapitalization:
                                    TextCapitalization.characters,
                                decoration: InputDecoration(
                                  hintText: 'Contoh: TK9X2A',
                                  filled: true,
                                  fillColor: AppColors.surfaceMuted,
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12),
                                    borderSide: BorderSide.none,
                                  ),
                                ),
                              ),
                              const Spacer(),
                              SizedBox(
                                width: double.infinity,
                                height: 48,
                                child: ElevatedButton(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: AppColors.primary,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                  ),
                                  onPressed: () async {
                                    final code = codeCtrl.text.trim();
                                    if (code.isEmpty) return;
                                    Navigator.pop(ctx);

                                    final result = await AppDataController
                                        .instance
                                        .joinBoardByCode(code);
                                    if (!context.mounted) return;

                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text(result['message'] ?? ''),
                                        backgroundColor:
                                            result['success'] == true
                                            ? AppColors.primary
                                            : AppColors.error,
                                      ),
                                    );
                                  },
                                  child: const Text(
                                    'Kirim / Gabung',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),

                          // TAB 2: EKSPLORASI BOARD PUBLIK
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Board Public terbuka untuk umum. Bergabung akan menjadikan Anda anggota dengan izin sesuai pengaturan board.',
                                style: AppTextStyles.cardSubtitle.copyWith(
                                  fontSize: 12,
                                ),
                              ),
                              const SizedBox(height: 10),
                              Expanded(
                                child: FutureBuilder<List<dynamic>>(
                                  future: BoardService.fetchPublicBoards(),
                                  builder: (context, snapshot) {
                                    if (snapshot.connectionState ==
                                        ConnectionState.waiting) {
                                      return const Center(
                                        child: CircularProgressIndicator(),
                                      );
                                    }
                                    final allPublic = snapshot.data ?? [];
                                    final availablePublic = allPublic.where((
                                      b,
                                    ) {
                                      final members =
                                          (b['board_members'] as List?) ?? [];
                                      final alreadyJoined = members.any(
                                        (m) => m['user_id']?.toString() == myId,
                                      );
                                      return b['created_by']?.toString() !=
                                              myId &&
                                          !alreadyJoined;
                                    }).toList();

                                    if (availablePublic.isEmpty) {
                                      return Center(
                                        child: Text(
                                          'Belum ada board publik baru tersedia.',
                                          style: AppTextStyles.cardSubtitle,
                                        ),
                                      );
                                    }

                                    return ListView.separated(
                                      padding: const EdgeInsets.only(
                                        bottom: 12,
                                      ),
                                      itemCount: availablePublic.length,
                                      separatorBuilder: (_, __) =>
                                          const Divider(height: 1),
                                      itemBuilder: (context, index) {
                                        final pb = availablePublic[index];
                                        final title =
                                            pb['title']?.toString() ??
                                            'Public Board';
                                        final ownerName =
                                            (pb['profiles'] as Map?)?['name'] ??
                                            'Manager';

                                        return ListTile(
                                          contentPadding: EdgeInsets.zero,
                                          title: Text(
                                            title,
                                            style: AppTextStyles.cardTitle
                                                .copyWith(fontSize: 14),
                                          ),
                                          subtitle: Text(
                                            'Dibuat oleh $ownerName • Public',
                                            style: AppTextStyles.cardSubtitle
                                                .copyWith(fontSize: 11),
                                          ),
                                          trailing: ElevatedButton(
                                            style: ElevatedButton.styleFrom(
                                              backgroundColor:
                                                  AppColors.primary,
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 14,
                                                    vertical: 6,
                                                  ),
                                            ),
                                            onPressed: () async {
                                              Navigator.pop(ctx);
                                              final res =
                                                  await AppDataController
                                                      .instance
                                                      .joinPublicBoard(
                                                        pb['id'].toString(),
                                                        title,
                                                      );
                                              if (!context.mounted) return;
                                              ScaffoldMessenger.of(context)
                                                  .showSnackBar(
                                                    SnackBar(
                                                      content: Text(
                                                        res['message'] ?? '',
                                                      ),
                                                      backgroundColor:
                                                          res['success'] == true
                                                          ? AppColors.primary
                                                          : AppColors.error,
                                                    ),
                                                  );
                                            },
                                            child: const Text(
                                              'Gabung',
                                              style: TextStyle(
                                                fontSize: 12,
                                                color: Colors.white,
                                              ),
                                            ),
                                          ),
                                        );
                                      },
                                    );
                                  },
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  List _getVisibleBoards(Map profile) {
    final boards = AppDataController.instance.boards;
    final myId = profile['id']?.toString() ?? '';

    return boards.where((b) {
      final isCreator = myId.isNotEmpty && b['created_by']?.toString() == myId;
      final members = b['members'] as List? ?? [];
      final isMember = members.any(
        (m) => myId.isNotEmpty && m['userId']?.toString() == myId,
      );
      return isCreator || isMember;
    }).toList();
  }

  void _showAllBoardsModal(BuildContext context, List visibleBoards) {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.surface,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: AppColors.border,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Semua Board (${visibleBoards.length})',
                  style: AppTextStyles.screenTitle.copyWith(fontSize: 18),
                ),
                const SizedBox(height: 12),
                ConstrainedBox(
                  constraints: BoxConstraints(
                    maxHeight: MediaQuery.of(context).size.height * 0.55,
                  ),
                  child: visibleBoards.isEmpty
                      ? Padding(
                          padding: const EdgeInsets.symmetric(vertical: 24),
                          child: Center(
                            child: Text(
                              'Belum ada board tersedia.',
                              style: AppTextStyles.cardSubtitle,
                            ),
                          ),
                        )
                      : ListView.builder(
                          shrinkWrap: true,
                          itemCount: visibleBoards.length,
                          itemBuilder: (context, index) {
                            final b = visibleBoards[index];
                            final title =
                                b['title']?.toString() ?? 'Untitled Board';
                            final taskCount = AppDataController.instance.tasks
                                .where((t) => t['boardId'] == b['id'])
                                .length;
                            Color boardColor = AppColors.primary;
                            if (b['color'] != null) {
                              boardColor = b['color'] is Color
                                  ? b['color'] as Color
                                  : Color(b['color'] as int);
                            }
                            return ListTile(
                              contentPadding: EdgeInsets.zero,
                              leading: Container(
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: boardColor.withOpacity(0.15),
                                  borderRadius: AppRadius.roundedMd,
                                ),
                                child: Icon(
                                  (b['icon'] as IconData?) ??
                                      Icons.folder_rounded,
                                  color: boardColor,
                                  size: 20,
                                ),
                              ),
                              title: Text(
                                title,
                                style: AppTextStyles.cardTitle.copyWith(
                                  fontSize: 14,
                                ),
                              ),
                              subtitle: Text(
                                '$taskCount tasks',
                                style: AppTextStyles.cardSubtitle.copyWith(
                                  fontSize: 12,
                                ),
                              ),
                              trailing: Icon(
                                Icons.chevron_right_rounded,
                                color: AppColors.textMuted,
                              ),
                              onTap: () {
                                Navigator.pop(ctx);
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => BoardScreen(
                                      boardId: b['id'].toString(),
                                      boardTitle: title,
                                    ),
                                  ),
                                );
                              },
                            );
                          },
                        ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _showAllActivitiesModal(BuildContext context, List activities) {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.surface,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: AppColors.border,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Semua Aktivitas Terbaru',
                  style: AppTextStyles.screenTitle.copyWith(fontSize: 18),
                ),
                const SizedBox(height: 12),
                ConstrainedBox(
                  constraints: BoxConstraints(
                    maxHeight: MediaQuery.of(context).size.height * 0.6,
                  ),
                  child: activities.isEmpty
                      ? Padding(
                          padding: const EdgeInsets.symmetric(vertical: 24),
                          child: Center(
                            child: Text(
                              'Belum ada aktivitas tercatat.',
                              style: AppTextStyles.cardSubtitle,
                            ),
                          ),
                        )
                      : ListView.builder(
                          shrinkWrap: true,
                          itemCount: activities.length,
                          itemBuilder: (context, index) {
                            final act = activities[index];
                            return _buildActivityItem(
                              context,
                              activity: act,
                              closeModalFirst: true,
                            );
                          },
                        ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _handleActivityTap(
    BuildContext context,
    Map<String, dynamic> activity, {
    bool closeModalFirst = false,
  }) {
    final String? targetId = activity['targetId']?.toString();
    final String? boardId = activity['boardId']?.toString();

    if (closeModalFirst && Navigator.canPop(context)) {
      Navigator.pop(context);
    }

    if (targetId != null && targetId.isNotEmpty) {
      final taskExists = AppDataController.instance.tasks.any(
        (t) => t['id']?.toString() == targetId,
      );
      if (taskExists) {
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => TaskDetailScreen(taskId: targetId)),
        );
        return;
      }
    }

    if (boardId != null && boardId.isNotEmpty) {
      final board = AppDataController.instance.boards.firstWhere(
        (b) => b['id']?.toString() == boardId,
        orElse: () => <String, dynamic>{},
      );
      if (board.isNotEmpty) {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => BoardScreen(
              boardId: boardId,
              boardTitle: board['title']?.toString() ?? 'Board',
            ),
          ),
        );
      }
    }
  }

  void _showGlobalSearchModal(BuildContext context, {required Map profile}) {
    final TextEditingController searchCtrl = TextEditingController();
    String query = '';

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        final bottomInset = MediaQuery.of(ctx).viewInsets.bottom;
        final systemNavPadding = MediaQuery.of(ctx).viewPadding.bottom;

        return StatefulBuilder(
          builder: (modalContext, setModalState) {
            final visibleBoards = _getVisibleBoards(profile);
            final visibleBoardIds = visibleBoards
                .map((b) => b['id']?.toString() ?? '')
                .toSet();

            final q = query.trim().toLowerCase();

            final matchedBoards = visibleBoards.where((b) {
              if (q.isEmpty) return true;
              final title = (b['title']?.toString() ?? '').toLowerCase();
              final desc = (b['desc']?.toString() ?? '').toLowerCase();
              final code = (b['code']?.toString() ?? '').toLowerCase();
              return title.contains(q) || desc.contains(q) || code.contains(q);
            }).toList();

            final matchedTasks = AppDataController.instance.tasks.where((t) {
              final boardId = t['boardId']?.toString() ?? '';
              if (!visibleBoardIds.contains(boardId)) return false;
              if (q.isEmpty) return true;
              final title = (t['title']?.toString() ?? '').toLowerCase();
              final desc = (t['desc']?.toString() ?? '').toLowerCase();
              final listName = (t['listName']?.toString() ?? '').toLowerCase();
              return title.contains(q) ||
                  desc.contains(q) ||
                  listName.contains(q);
            }).toList();

            return SafeArea(
              top: false,
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  20,
                  14,
                  20,
                  bottomInset > 0 ? bottomInset + 12 : systemNavPadding + 16,
                ),
                child: SizedBox(
                  height: MediaQuery.of(context).size.height * 0.72,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Center(
                        child: Container(
                          width: 40,
                          height: 4,
                          decoration: BoxDecoration(
                            color: AppColors.border,
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      Text(
                        'Pencarian Global',
                        style: AppTextStyles.screenTitle.copyWith(fontSize: 18),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: searchCtrl,
                        autofocus: true,
                        style: AppTextStyles.inputText,
                        onChanged: (val) => setModalState(() => query = val),
                        decoration: InputDecoration(
                          hintText: 'Cari nama board, kode, atau judul task...',
                          hintStyle: AppTextStyles.cardSubtitle,
                          prefixIcon: Icon(
                            Icons.search_rounded,
                            color: AppColors.primary,
                          ),
                          suffixIcon: query.isNotEmpty
                              ? IconButton(
                                  icon: Icon(
                                    Icons.close_rounded,
                                    color: AppColors.textMuted,
                                    size: 20,
                                  ),
                                  onPressed: () {
                                    searchCtrl.clear();
                                    setModalState(() => query = '');
                                  },
                                )
                              : null,
                          filled: true,
                          fillColor: AppColors.surfaceMuted,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: BorderSide.none,
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Expanded(
                        child: (matchedBoards.isEmpty && matchedTasks.isEmpty)
                            ? Center(
                                child: Text(
                                  'Tidak ditemukan board atau task untuk "$query".',
                                  textAlign: TextAlign.center,
                                  style: AppTextStyles.cardSubtitle,
                                ),
                              )
                            : ListView(
                                physics: const BouncingScrollPhysics(),
                                children: [
                                  if (matchedBoards.isNotEmpty) ...[
                                    Text(
                                      'Boards (${matchedBoards.length})',
                                      style: AppTextStyles.sectionTitle
                                          .copyWith(fontSize: 14),
                                    ),
                                    const SizedBox(height: 8),
                                    ...matchedBoards.map((b) {
                                      final boardId = b['id'].toString();
                                      final title =
                                          b['title']?.toString() ??
                                          'Untitled Board';
                                      Color boardColor = AppColors.primary;
                                      if (b['color'] != null) {
                                        boardColor = b['color'] is Color
                                            ? b['color'] as Color
                                            : Color(b['color'] as int);
                                      }
                                      return ListTile(
                                        contentPadding: EdgeInsets.zero,
                                        leading: Container(
                                          padding: const EdgeInsets.all(10),
                                          decoration: BoxDecoration(
                                            color: boardColor.withOpacity(0.15),
                                            borderRadius: AppRadius.roundedMd,
                                          ),
                                          child: Icon(
                                            Icons.folder_rounded,
                                            color: boardColor,
                                            size: 20,
                                          ),
                                        ),
                                        title: Text(
                                          title,
                                          style: AppTextStyles.cardTitle
                                              .copyWith(fontSize: 14),
                                        ),
                                        subtitle: Text(
                                          b['privacy']?.toString() ?? 'Private',
                                          style: AppTextStyles.cardSubtitle
                                              .copyWith(fontSize: 11),
                                        ),
                                        trailing: Icon(
                                          Icons.chevron_right_rounded,
                                          color: AppColors.textMuted,
                                        ),
                                        onTap: () {
                                          Navigator.pop(ctx);
                                          Navigator.push(
                                            context,
                                            MaterialPageRoute(
                                              builder: (_) => BoardScreen(
                                                boardId: boardId,
                                                boardTitle: title,
                                              ),
                                            ),
                                          );
                                        },
                                      );
                                    }),
                                    const SizedBox(height: 16),
                                  ],
                                  if (matchedTasks.isNotEmpty) ...[
                                    Text(
                                      'Tasks (${matchedTasks.length})',
                                      style: AppTextStyles.sectionTitle
                                          .copyWith(fontSize: 14),
                                    ),
                                    const SizedBox(height: 8),
                                    ...matchedTasks.map((t) {
                                      final taskId = t['id']?.toString() ?? '';
                                      final title =
                                          t['title']?.toString() ??
                                          'Untitled Task';
                                      final isDone = t['isDone'] == true;
                                      final board = visibleBoards.firstWhere(
                                        (b) => b['id'] == t['boardId'],
                                        orElse: () => {'title': 'Board'},
                                      );
                                      return ListTile(
                                        contentPadding: EdgeInsets.zero,
                                        leading: Container(
                                          padding: const EdgeInsets.all(10),
                                          decoration: BoxDecoration(
                                            color: isDone
                                                ? AppColors.success.withOpacity(
                                                    0.15,
                                                  )
                                                : AppColors.primarySurface,
                                            borderRadius: AppRadius.roundedMd,
                                          ),
                                          child: Icon(
                                            isDone
                                                ? Icons.check_circle_rounded
                                                : Icons.task_alt_rounded,
                                            color: isDone
                                                ? AppColors.success
                                                : AppColors.primary,
                                            size: 20,
                                          ),
                                        ),
                                        title: Text(
                                          title,
                                          style: AppTextStyles.cardTitle
                                              .copyWith(
                                                fontSize: 14,
                                                decoration: isDone
                                                    ? TextDecoration.lineThrough
                                                    : null,
                                              ),
                                        ),
                                        subtitle: Text(
                                          '${board['title']} • ${t['listName'] ?? 'To Do'}',
                                          style: AppTextStyles.cardSubtitle
                                              .copyWith(fontSize: 11),
                                        ),
                                        trailing: Icon(
                                          Icons.chevron_right_rounded,
                                          color: AppColors.textMuted,
                                        ),
                                        onTap: () {
                                          Navigator.pop(ctx);
                                          Navigator.push(
                                            context,
                                            MaterialPageRoute(
                                              builder: (_) => TaskDetailScreen(
                                                taskId: taskId,
                                              ),
                                            ),
                                          );
                                        },
                                      );
                                    }),
                                  ],
                                ],
                              ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    // Role global akun hanya menentukan kapabilitas membuat board baru.
    // Hak mengelola board tertentu selalu dicek lewat `canManageBoard(boardId)`.
    final bool canCreateBoard =
        AppDataController.instance.currentUserRole == 'Pembuat Board';
    final profile = AppDataController.instance.currentUserProfile;

    return Scaffold(
      backgroundColor: AppColors.background,
      floatingActionButton: FloatingActionButton(
        onPressed: () {
          if (canCreateBoard) {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => const CreateBoardScreen(),
              ),
            );
          } else {
            _showJoinOrExploreBoardModal(context);
          }
        },
        backgroundColor: AppColors.primary,
        elevation: 3,
        shape: const CircleBorder(),
        child: Icon(
          canCreateBoard ? Icons.add : Icons.group_add_rounded,
          color: AppColors.textLight,
          size: 26,
        ),
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          final userId = AppDataController.instance.currentUserProfile['id'];
          if (userId != null && userId.toString().isNotEmpty) {
            await AppDataController.instance.loadUserBoards(userId.toString());
            await AppDataController.instance.refreshNotifications();
          }
        },
        child: Stack(
          children: [
            TopDecorBlob(size: 150),
            SafeArea(
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(
                  parent: BouncingScrollPhysics(),
                ),
                padding: AppSpacing.screenPadding,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Flexible(
                                    child: Text(
                                      'Hello, ${profile['name']}',
                                      style: AppTextStyles.screenTitle,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  const Text(
                                    '👋',
                                    style: TextStyle(fontSize: 22),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(
                                "Keep going! You're on track.",
                                style: AppTextStyles.cardSubtitle,
                              ),
                            ],
                          ),
                        ),
                        Row(
                          children: [
                            // Notifikasi: badge unread + langsung pindah ke tab Notification
                            ListenableBuilder(
                              listenable: AppDataController.instance,
                              builder: (context, _) {
                                final hasUnread = AppDataController
                                    .instance
                                    .notifications
                                    .any((n) => n['isRead'] != true);
                                return IconButton(
                                  tooltip: 'Notifikasi',
                                  onPressed: () => AppDataController.instance
                                      .switchMainTab(2),
                                  icon: Stack(
                                    clipBehavior: Clip.none,
                                    children: [
                                      Icon(
                                        Icons.notifications_none_rounded,
                                        color: AppColors.textPrimary,
                                        size: 22,
                                      ),
                                      if (hasUnread)
                                        Positioned(
                                          top: 0,
                                          right: 0,
                                          child: Container(
                                            width: 8,
                                            height: 8,
                                            decoration: const BoxDecoration(
                                              color: AppColors.error,
                                              shape: BoxShape.circle,
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                );
                              },
                            ),
                            // Pencarian global (satu-satunya ikon search di header)
                            IconButton(
                              tooltip: 'Pencarian global',
                              icon: Icon(
                                Icons.search_rounded,
                                color: AppColors.textPrimary,
                                size: 22,
                              ),
                              onPressed: () => _showGlobalSearchModal(
                                context,
                                profile: profile,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),

                    // MY BOARDS
                    // MY BOARDS
                    Row(
                      children: [
                        Expanded(
                          child: _buildSectionHeader(
                            'My Boards',
                            onViewAll: () {
                              final visible = _getVisibleBoards(profile);
                              _showAllBoardsModal(context, visible);
                            },
                          ),
                        ),
                        if (canCreateBoard) ...[
                          const SizedBox(width: 8),
                          IconButton(
                            tooltip: 'Gabung / Eksplorasi Board',
                            icon: const Icon(
                              Icons.group_add_rounded,
                              color: AppColors.primary,
                              size: 20,
                            ),
                            onPressed: () =>
                                _showJoinOrExploreBoardModal(context),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      height: 116,
                      child: ListenableBuilder(
                        listenable: AppDataController.instance,
                        builder: (context, _) {
                          final visibleBoards = _getVisibleBoards(profile);

                          if (visibleBoards.isEmpty) {
                            return Center(
                              child: Text(
                                canCreateBoard
                                    ? 'Belum ada board. Buat baru!'
                                    : 'Anda belum bergabung ke board manapun.',
                                style: AppTextStyles.cardSubtitle,
                              ),
                            );
                          }
                          return ListView.builder(
                            scrollDirection: Axis.horizontal,
                            physics: const BouncingScrollPhysics(),
                            itemCount: visibleBoards.length,
                            itemBuilder: (context, index) {
                              final b = visibleBoards[index];
                              final taskCount = AppDataController.instance.tasks
                                  .where((t) => t['boardId'] == b['id'])
                                  .length;
                              Color? boardColor;
                              if (b['color'] != null) {
                                boardColor = b['color'] is Color
                                    ? b['color'] as Color
                                    : Color(b['color'] as int);
                              }
                              return _buildBoardCard(
                                context,
                                boardId: b['id'].toString(),
                                title: b['title'] ?? 'Untitled Board',
                                taskCount: '$taskCount tasks',
                                icon:
                                    (b['icon'] as IconData?) ??
                                    Icons.folder_rounded,
                                iconBg:
                                    (b['iconBg'] as Color?) ??
                                    (boardColor?.withOpacity(0.15) ??
                                        AppColors.primarySurface),
                                iconColor:
                                    (b['iconColor'] as Color?) ??
                                    (boardColor ?? AppColors.primary),
                                coverUrl: b['coverUrl']?.toString() ?? '',
                              );
                            },
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 24),

                    // TODAY'S TASKS (REAL-TIME DARI SUPABASE)
                    _buildSectionHeader(
                      "Today's Tasks",
                      onViewAll: () {
                        // Indeks 1 = TasksTab pada MainNavigationScreen
                        AppDataController.instance.switchMainTab(1);
                      },
                    ),
                    const SizedBox(height: 12),
                    ListenableBuilder(
                      listenable: AppDataController.instance,
                      builder: (context, _) {
                        final visibleBoardIds = _getVisibleBoards(profile)
                            .map((b) => b['id']?.toString() ?? '')
                            .toSet();

                        final todayTasks = AppDataController.instance
                            .getTodayTasks(visibleBoardIds: visibleBoardIds);

                        if (todayTasks.isEmpty) {
                          return Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(
                              vertical: 14,
                              horizontal: 14,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.surface,
                              borderRadius: AppRadius.roundedLg,
                              border: Border.all(color: AppColors.borderLight),
                            ),
                            child: Text(
                              'Tidak ada tugas dengan tenggat hari ini.',
                              style: AppTextStyles.cardSubtitle,
                            ),
                          );
                        }
                        return Column(
                          children: todayTasks
                              .map(
                                (task) => _buildTaskItem(context, task: task),
                              )
                              .toList(),
                        );
                      },
                    ),
                    const SizedBox(height: 24),

                    // RECENT ACTIVITY (REAL-TIME & PERMANEN DARI SUPABASE)
                    _buildSectionHeader(
                      'Recent Activity',
                      onViewAll: () {
                        _showAllActivitiesModal(
                          context,
                          AppDataController.instance.recentActivities,
                        );
                      },
                    ),
                    const SizedBox(height: 12),
                    ListenableBuilder(
                      listenable: AppDataController.instance,
                      builder: (context, _) {
                        final activities =
                            AppDataController.instance.recentActivities;
                        if (activities.isEmpty) {
                          return Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(
                              vertical: 14,
                              horizontal: 14,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.surface,
                              borderRadius: AppRadius.roundedLg,
                              border: Border.all(color: AppColors.borderLight),
                            ),
                            child: Text(
                              'Belum ada aktivitas tercatat.',
                              style: AppTextStyles.cardSubtitle,
                            ),
                          );
                        }
                        // Tampilkan maksimal 5 aktivitas terbaru di beranda
                        final previewActivities = activities.take(5).toList();
                        return Column(
                          children: previewActivities
                              .map(
                                (act) =>
                                    _buildActivityItem(context, activity: act),
                              )
                              .toList(),
                        );
                      },
                    ),
                    const SizedBox(height: 20),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionHeader(String title, {required VoidCallback onViewAll}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(title, style: AppTextStyles.sectionTitle),
        GestureDetector(
          onTap: onViewAll,
          child: Row(
            children: [
              Text('View all', style: AppTextStyles.sectionAction),
              const SizedBox(width: 2),
              Icon(Icons.chevron_right, size: 16, color: AppColors.textMuted),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildBoardCard(
    BuildContext context, {
    required String boardId,
    required String title,
    required String taskCount,
    required IconData icon,
    required Color iconBg,
    required Color iconColor,
    String coverUrl = '',
  }) {
    final hasCover = coverUrl.trim().isNotEmpty;

    return GestureDetector(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) =>
                BoardScreen(boardId: boardId, boardTitle: title),
          ),
        );
      },
      child: Container(
        width: 130,
        margin: const EdgeInsets.only(right: 12),
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: AppRadius.roundedLg,
          border: Border.all(color: AppColors.borderLight, width: 1.2),
          boxShadow: [AppShadows.card],
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (hasCover)
              Image.network(
                coverUrl,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => Container(color: iconBg),
              ),
            if (hasCover)
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0x00000000), Color(0xB3000000)],
                  ),
                ),
              ),
            Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: hasCover ? const Color(0x33FFFFFF) : iconBg,
                      borderRadius: AppRadius.roundedMd,
                    ),
                    child: Icon(
                      icon,
                      size: 20,
                      color: hasCover ? Colors.white : iconColor,
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: AppTextStyles.cardTitle.copyWith(
                          fontSize: 13,
                          color: hasCover ? Colors.white : null,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        taskCount,
                        style: AppTextStyles.cardSubtitle.copyWith(
                          fontSize: 11,
                          color: hasCover ? Colors.white70 : null,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTaskItem(
    BuildContext context, {
    required Map<String, dynamic> task,
  }) {
    final String taskId = task['id']?.toString() ?? '';
    final priority = task['priority']?.toString() ?? 'Low';
    final isDone = task['isDone'] == true;
    final isOverdue = AppDataController.instance.isTaskOverdue(task);
    final board = AppDataController.instance.boards.firstWhere(
      (b) => b['id'] == task['boardId'],
      orElse: () => {'title': 'Board'},
    );

    final String dueDateLabel =
        (task['dueDate']?.toString() ?? task['date']?.toString() ?? 'Hari ini')
            .trim();
    final String dueTimeLabel = (task['dueTime']?.toString() ?? '').trim();
    final String scheduleText =
        (dueTimeLabel.isNotEmpty && dueTimeLabel != 'Waktu')
        ? '$dueDateLabel • $dueTimeLabel'
        : dueDateLabel;

    Color priorityBg = AppColors.priorityLowBg;
    Color priorityTextColor = AppColors.priorityLowText;
    if (priority == 'High') {
      priorityBg = AppColors.priorityHighBg;
      priorityTextColor = AppColors.priorityHighText;
    } else if (priority == 'Medium') {
      priorityBg = AppColors.priorityMediumBg;
      priorityTextColor = AppColors.priorityMediumText;
    }

    return GestureDetector(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => TaskDetailScreen(taskId: taskId)),
        );
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: AppRadius.roundedLg,
          border: Border.all(
            color: isOverdue
                ? AppColors.error.withOpacity(0.45)
                : AppColors.borderLight,
            width: 1.2,
          ),
          boxShadow: [AppShadows.card],
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            GestureDetector(
              onTap: () {
                if (!AppDataController.instance.canUserEditTask(taskId)) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text(
                        'Tugas dikunci karena melewati tenggat waktu.',
                      ),
                      backgroundColor: AppColors.error,
                    ),
                  );
                  return;
                }
                AppDataController.instance.toggleTaskCompletion(taskId);
              },
              child: Container(
                width: 20,
                height: 20,
                decoration: BoxDecoration(
                  color: isDone ? AppColors.primary : Colors.transparent,
                  borderRadius: AppRadius.roundedXs,
                  border: Border.all(
                    color: isDone
                        ? AppColors.primary
                        : (isOverdue ? AppColors.error : AppColors.border),
                    width: 1.5,
                  ),
                ),
                child: isDone
                    ? const Icon(Icons.check, size: 14, color: Colors.white)
                    : null,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    task['title']?.toString() ?? 'Untitled Task',
                    style: AppTextStyles.cardTitle.copyWith(
                      fontSize: 13,
                      decoration: isDone ? TextDecoration.lineThrough : null,
                      color: isDone
                          ? AppColors.textMuted
                          : AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '${board['title']} • $scheduleText',
                    style: AppTextStyles.cardSubtitle.copyWith(
                      fontSize: 11,
                      color: isOverdue
                          ? AppColors.error
                          : AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: priorityBg,
                borderRadius: AppRadius.roundedPill,
              ),
              child: Text(
                priority,
                style: AppTextStyles.badgeText.copyWith(
                  color: priorityTextColor,
                  fontSize: 10,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildActivityItem(
    BuildContext context, {
    required Map<String, dynamic> activity,
    bool closeModalFirst = false,
  }) {
    final String title = activity['title']?.toString() ?? '';
    final String time = activity['time']?.toString() ?? '';
    final bool hasLink =
        (activity['targetId']?.toString().isNotEmpty ?? false) ||
        (activity['boardId']?.toString().isNotEmpty ?? false);

    return GestureDetector(
      onTap: hasLink
          ? () => _handleActivityTap(
              context,
              activity,
              closeModalFirst: closeModalFirst,
            )
          : null,
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: AppRadius.roundedMd,
          border: Border.all(color: AppColors.borderLight.withOpacity(0.6)),
        ),
        child: Row(
          children: [
            CircleAvatar(
              radius: 16,
              backgroundColor: AppColors.primarySurface,
              child: const Icon(
                Icons.history_rounded,
                size: 18,
                color: AppColors.primary,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: AppTextStyles.cardTitle.copyWith(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    time,
                    style: AppTextStyles.cardSubtitle.copyWith(fontSize: 11),
                  ),
                ],
              ),
            ),
            if (hasLink)
              Icon(
                Icons.chevron_right_rounded,
                color: AppColors.textMuted,
                size: 18,
              ),
          ],
        ),
      ),
    );
  }
}
