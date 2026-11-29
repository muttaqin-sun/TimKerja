import 'package:flutter/material.dart';

import '../data/app_data.dart';
import '../theme/app_theme.dart';
import '../widgets/top_decor_blob.dart';
import 'task_detail_screen.dart';

class TasksTab extends StatefulWidget {
  const TasksTab({super.key});

  @override
  State<TasksTab> createState() => _TasksTabState();
}

class _TasksTabState extends State<TasksTab> {
  String _selectedFilter = 'All';
  bool _onlyMyTasks = false;
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: Stack(
        children: [
          TopDecorBlob(size: 150),
          SafeArea(
            child: Padding(
              padding: AppSpacing.screenPadding,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Tasks', style: AppTextStyles.screenTitle),
                  const SizedBox(height: 16),

                  // Pill-shaped Search Bar
                  Container(
                    height: 48,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: AppRadius.roundedPill,
                      border: Border.all(
                        color: AppColors.borderLight,
                        width: 1.2,
                      ),
                      boxShadow: const [AppShadows.subtleBorder],
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.search_rounded,
                          color: AppColors.textMuted,
                          size: 20,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextField(
                            controller: _searchController,
                            onChanged: (value) {
                              setState(() {
                                _searchQuery = value.toLowerCase();
                              });
                            },
                            decoration: InputDecoration(
                              hintText: 'Search tasks...',
                              hintStyle: AppTextStyles.cardSubtitle.copyWith(
                                fontSize: 13,
                              ),
                              border: InputBorder.none,
                              enabledBorder: InputBorder.none,
                              focusedBorder: InputBorder.none,
                              contentPadding: EdgeInsets.zero,
                              isDense: true,
                            ),
                            style: AppTextStyles.cardTitle.copyWith(
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                        Icon(
                          Icons.tune_rounded,
                          color: AppColors.textSecondary,
                          size: 18,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Pill Filter Chips (Status + Filter "Tugas Saya")
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    physics: const BouncingScrollPhysics(),
                    child: Row(
                      children: [
                        // Chip Filter Tugas Saya
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: GestureDetector(
                            onTap: () {
                              setState(() {
                                _onlyMyTasks = !_onlyMyTasks;
                              });
                            },
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 200),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 8,
                              ),
                              decoration: BoxDecoration(
                                color: _onlyMyTasks
                                    ? AppColors.primary
                                    : AppColors.surface,
                                borderRadius: AppRadius.roundedPill,
                                border: Border.all(
                                  color: _onlyMyTasks
                                      ? AppColors.primary
                                      : AppColors.borderLight,
                                  width: 1.2,
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.person_pin_rounded,
                                    size: 15,
                                    color: _onlyMyTasks
                                        ? AppColors.textLight
                                        : AppColors.primary,
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    'Tugas Saya',
                                    style: AppTextStyles.filterChipText
                                        .copyWith(
                                          color: _onlyMyTasks
                                              ? AppColors.textLight
                                              : AppColors.textSecondary,
                                          fontWeight: _onlyMyTasks
                                              ? FontWeight.w600
                                              : FontWeight.w500,
                                        ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),

                        // Chip Filter Status
                        ...['All', 'To Do', 'In Progress', 'Done'].map((
                          filter,
                        ) {
                          final isSelected = _selectedFilter == filter;
                          return Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: GestureDetector(
                              onTap: () {
                                setState(() {
                                  _selectedFilter = filter;
                                });
                              },
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 200),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 8,
                                ),
                                decoration: BoxDecoration(
                                  color: isSelected
                                      ? AppColors.primary
                                      : AppColors.surface,
                                  borderRadius: AppRadius.roundedPill,
                                  border: Border.all(
                                    color: isSelected
                                        ? AppColors.primary
                                        : AppColors.borderLight,
                                    width: 1.2,
                                  ),
                                ),
                                child: Text(
                                  filter,
                                  style: AppTextStyles.filterChipText.copyWith(
                                    color: isSelected
                                        ? AppColors.textLight
                                        : AppColors.textSecondary,
                                    fontWeight: isSelected
                                        ? FontWeight.w600
                                        : FontWeight.w500,
                                  ),
                                ),
                              ),
                            ),
                          );
                        }),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Task Cards List (Reaktif Membaca AppDataController)
                  Expanded(
                    child: ListenableBuilder(
                      listenable: AppDataController.instance,
                      builder: (context, _) {
                        // 1. Ambil data asli
                        List displayTasks = AppDataController.instance.tasks
                            .map((t) => Map<String, dynamic>.from(t as Map))
                            .toList();

                        // 2. Filter "Tugas Saya" (berdasarkan penugasan task_members)
                        if (_onlyMyTasks) {
                          final currentUserId =
                              AppDataController
                                  .instance
                                  .currentUserProfile['id']
                                  ?.toString() ??
                              '';
                          displayTasks = displayTasks.where((t) {
                            final members = (t['members'] as List?) ?? [];
                            return members.any(
                              (m) =>
                                  m is Map &&
                                  m['userId']?.toString() == currentUserId,
                            );
                          }).toList();
                        }

                        // 3. Filter Kategori (All, To Do, dsb)
                        if (_selectedFilter != 'All') {
                          displayTasks = displayTasks
                              .where((t) => t['status'] == _selectedFilter)
                              .toList();
                        }

                        // 4. Filter Pencarian Teks
                        if (_searchQuery.isNotEmpty) {
                          displayTasks = displayTasks
                              .where(
                                (t) => t['title']
                                    .toString()
                                    .toLowerCase()
                                    .contains(_searchQuery),
                              )
                              .toList();
                        }

                        if (displayTasks.isEmpty) {
                          return Center(
                            child: Text(
                              'Tidak ada tugas yang sesuai.',
                              style: AppTextStyles.cardSubtitle,
                            ),
                          );
                        }

                        return ListView.builder(
                          physics: const BouncingScrollPhysics(),
                          itemCount: displayTasks.length,
                          itemBuilder: (context, index) {
                            final task = displayTasks[index];
                            return _buildTaskCard(task);
                          },
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTaskCard(Map<String, dynamic> task) {
    final String taskId = task['id']?.toString() ?? '';
    final bool isCompleted = task['isDone'] == true;
    final String priority = task['priority']?.toString() ?? 'Low';
    final String reviewStatus = task['reviewStatus']?.toString() ?? 'none';
    final bool isLocked = !AppDataController.instance.canUserEditTask(taskId);
    final List taskMembers = (task['members'] as List?) ?? [];

    // Cari nama board berdasarkan boardId
    final board = AppDataController.instance.boards.firstWhere(
      (b) => b['id'] == task['boardId'],
      orElse: () => {'title': 'Unknown Board'},
    );
    final boardName = board['title']?.toString() ?? 'Unknown Board';

    Color badgeBgColor;
    Color badgeTextColor;
    if (priority == 'High') {
      badgeBgColor = AppColors.priorityHighBg;
      badgeTextColor = AppColors.priorityHighText;
    } else if (priority == 'Medium') {
      badgeBgColor = AppColors.priorityMediumBg;
      badgeTextColor = AppColors.priorityMediumText;
    } else {
      badgeBgColor = AppColors.priorityLowBg;
      badgeTextColor = AppColors.priorityLowText;
    }

    return GestureDetector(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => TaskDetailScreen(taskId: taskId)),
        );
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: AppRadius.roundedLg,
          border: Border.all(
            color: isLocked && !isCompleted
                ? AppColors.error.withOpacity(0.4)
                : AppColors.borderLight,
            width: 1.2,
          ),
          boxShadow: const [AppShadows.card],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                GestureDetector(
                  onTap: () {
                    if (!AppDataController.instance.canUserEditTask(taskId)) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                            'Tugas melewati tenggat waktu (Terkunci). Hubungi Manager untuk perpanjangan waktu.',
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
                    margin: const EdgeInsets.only(top: 2),
                    decoration: BoxDecoration(
                      color: isCompleted
                          ? AppColors.primary
                          : (isLocked
                                ? AppColors.error.withOpacity(0.08)
                                : Colors.transparent),
                      borderRadius: AppRadius.roundedXs,
                      border: Border.all(
                        color: isCompleted
                            ? AppColors.primary
                            : (isLocked ? AppColors.error : AppColors.border),
                        width: 1.5,
                      ),
                    ),
                    child: isCompleted
                        ? const Icon(Icons.check, size: 14, color: Colors.white)
                        : (isLocked
                              ? const Icon(
                                  Icons.lock_rounded,
                                  size: 12,
                                  color: AppColors.error,
                                )
                              : null),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        task['title']?.toString() ?? '',
                        style: AppTextStyles.cardTitle.copyWith(
                          fontSize: 13,
                          decoration: isCompleted
                              ? TextDecoration.lineThrough
                              : null,
                          color: isCompleted
                              ? AppColors.textMuted
                              : AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        boardName,
                        style: AppTextStyles.cardSubtitle.copyWith(
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: badgeBgColor,
                    borderRadius: AppRadius.roundedPill,
                  ),
                  child: Text(
                    priority,
                    style: AppTextStyles.badgeText.copyWith(
                      color: badgeTextColor,
                      fontSize: 10,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.only(left: 30),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.calendar_today_rounded,
                              size: 13,
                              color: isLocked && !isCompleted
                                  ? AppColors.error
                                  : AppColors.textMuted,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              task['date']?.toString() ?? 'No Date',
                              style: AppTextStyles.cardSubtitle.copyWith(
                                fontSize: 11,
                                color: isLocked && !isCompleted
                                    ? AppColors.error
                                    : null,
                                fontWeight: isLocked && !isCompleted
                                    ? FontWeight.w600
                                    : null,
                              ),
                            ),
                          ],
                        ),

                        // Badge Status Validasi Manager
                        if (reviewStatus != 'none')
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: reviewStatus == 'approved'
                                  ? AppColors.success.withOpacity(0.15)
                                  : reviewStatus == 'revision'
                                  ? AppColors.error.withOpacity(0.15)
                                  : AppColors.warning.withOpacity(0.15),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              reviewStatus == 'approved'
                                  ? 'Valid'
                                  : reviewStatus == 'revision'
                                  ? 'Perlu Revisi'
                                  : 'Menunggu Validasi',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: reviewStatus == 'approved'
                                    ? AppColors.success
                                    : reviewStatus == 'revision'
                                    ? AppColors.error
                                    : AppColors.warning,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  if (taskMembers.isNotEmpty)
                    CircleAvatar(
                      radius: 11,
                      backgroundColor: Color(
                        taskMembers.first['color'] is int
                            ? taskMembers.first['color'] as int
                            : 0xFF00A896,
                      ),
                      child: Text(
                        (taskMembers.first['name']?.toString() ?? 'U')
                            .characters
                            .first
                            .toUpperCase(),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    )
                  else
                    CircleAvatar(
                      radius: 11,
                      backgroundColor: AppColors.primarySurface,
                      child: const Icon(
                        Icons.person_rounded,
                        size: 13,
                        color: AppColors.primary,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
