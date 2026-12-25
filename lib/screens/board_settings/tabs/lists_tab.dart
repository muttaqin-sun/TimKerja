import 'package:flutter/material.dart';

import '../../../../data/app_data.dart';
import '../../../../main.dart';
import '../../../../theme/app_theme.dart';

class ListsTab extends StatefulWidget {
  final String boardId;
  final bool isManager;

  const ListsTab({super.key, required this.boardId, required this.isManager});

  @override
  State<ListsTab> createState() => _ListsTabState();
}

class _ListsTabState extends State<ListsTab> {
  final Map<String, int> _listColors = {};

  final List<int> _availableColors = [
    0xFF94A3B8, // Abu-abu
    0xFF3B82F6, // Biru
    0xFFFBBF24, // Kuning
    0xFF22C55E, // Hijau
    0xFF8B5CF6, // Ungu
    0xFFEF4444, // Merah
    0xFF00A896, // Tosca
    0xFFF43F5E, // Pink
  ];

  @override
  void initState() {
    super.initState();
    _loadListColors();
  }

  Future<void> _loadListColors() async {
    try {
      final rows = await supabase
          .from('board_lists')
          .select('title, color')
          .eq('board_id', widget.boardId);
      if (!mounted) return;
      setState(() {
        for (final row in rows) {
          if (row['title'] != null && row['color'] is int) {
            _listColors[row['title'].toString()] = row['color'] as int;
          }
        }
      });
    } catch (_) {
      // Kolom color opsional di database; tetap gunakan warna lokal jika belum ada
    }
  }

  int _getListColor(String listName, int index) {
    if (_listColors.containsKey(listName)) {
      return _listColors[listName]!;
    }
    final defaults = [0xFF94A3B8, 0xFF3B82F6, 0xFFFBBF24, 0xFF22C55E];
    return index < defaults.length ? defaults[index] : _availableColors[0];
  }

  void _showAddListDialog() {
    final ctrl = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        shape: RoundedRectangleBorder(borderRadius: AppRadius.roundedLg),
        title: Text(
          'Tambah List Baru',
          style: AppTextStyles.screenTitle.copyWith(fontSize: 18),
        ),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          style: AppTextStyles.inputText,
          decoration: const InputDecoration(
            hintText: 'Contoh: Sedang Dikerjakan',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text('Batal', style: TextStyle(color: AppColors.textMuted)),
          ),
          ElevatedButton(
            onPressed: () async {
              final title = ctrl.text.trim();
              if (title.isEmpty) return;
              Navigator.pop(ctx);
              await AppDataController.instance.addBoardList(
                widget.boardId,
                title,
              );
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('List "$title" ditambahkan'),
                    backgroundColor: AppColors.primary,
                  ),
                );
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
            ),
            child: const Text('Tambah'),
          ),
        ],
      ),
    );
  }

  void _showOptionsModal(String listName, int index, bool isLocked) {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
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
                Text(
                  'Kelola "$listName"',
                  style: AppTextStyles.cardTitle.copyWith(fontSize: 16),
                ),
                const SizedBox(height: 12),
                ListTile(
                  leading: const Icon(
                    Icons.edit_outlined,
                    color: AppColors.primary,
                  ),
                  title: Text('Ubah Nama List', style: AppTextStyles.inputText),
                  onTap: () {
                    Navigator.pop(context);
                    _showRenameDialog(listName);
                  },
                ),
                ListTile(
                  leading: const Icon(
                    Icons.palette_outlined,
                    color: AppColors.primary,
                  ),
                  title: Text(
                    'Ubah Warna List',
                    style: AppTextStyles.inputText,
                  ),
                  onTap: () {
                    Navigator.pop(context);
                    _showColorPickerDialog(listName, index);
                  },
                ),
                ListTile(
                  leading: Icon(
                    isLocked
                        ? Icons.lock_open_rounded
                        : Icons.lock_outline_rounded,
                    color: AppColors.primary,
                  ),
                  title: Text(
                    isLocked ? 'Buka Kunci List' : 'Kunci List',
                    style: AppTextStyles.inputText,
                  ),
                  onTap: () async {
                    Navigator.pop(context);
                    await AppDataController.instance.toggleListLock(
                      widget.boardId,
                      listName,
                    );
                  },
                ),
                Divider(height: 1, color: AppColors.borderLight),
                ListTile(
                  leading: const Icon(
                    Icons.delete_outline_rounded,
                    color: AppColors.error,
                  ),
                  title: const Text(
                    'Hapus List',
                    style: TextStyle(
                      color: AppColors.error,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  onTap: () {
                    Navigator.pop(context);
                    _showDeleteListDialog(listName);
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _showRenameDialog(String oldName) {
    final TextEditingController ctrl = TextEditingController(text: oldName);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        shape: RoundedRectangleBorder(borderRadius: AppRadius.roundedLg),
        title: Text(
          'Ubah Nama List',
          style: AppTextStyles.screenTitle.copyWith(fontSize: 18),
        ),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          style: AppTextStyles.inputText,
          decoration: const InputDecoration(
            hintText: 'Masukkan nama list baru...',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text('Batal', style: TextStyle(color: AppColors.textMuted)),
          ),
          ElevatedButton(
            onPressed: () async {
              final newName = ctrl.text.trim();
              if (newName.isNotEmpty && newName != oldName) {
                if (_listColors.containsKey(oldName)) {
                  setState(() {
                    _listColors[newName] = _listColors[oldName]!;
                    _listColors.remove(oldName);
                  });
                }

                Navigator.pop(ctx);
                await AppDataController.instance.renameBoardList(
                  widget.boardId,
                  oldName,
                  newName,
                );

                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Nama list berhasil diubah'),
                      backgroundColor: AppColors.primary,
                    ),
                  );
                }
              }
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

  void _showColorPickerDialog(String listName, int index) {
    int currentColor = _getListColor(listName, index);

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setModalState) {
          return AlertDialog(
            backgroundColor: AppColors.surface,
            shape: RoundedRectangleBorder(borderRadius: AppRadius.roundedLg),
            title: Text(
              'Ubah Warna List',
              style: AppTextStyles.screenTitle.copyWith(fontSize: 18),
            ),
            content: Wrap(
              spacing: 12,
              runSpacing: 12,
              children: _availableColors.map((colorVal) {
                final isSelected = currentColor == colorVal;
                return GestureDetector(
                  onTap: () {
                    setModalState(() {
                      currentColor = colorVal;
                    });
                  },
                  child: Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: Color(colorVal),
                      borderRadius: BorderRadius.circular(12),
                      border: isSelected
                          ? Border.all(color: AppColors.primaryDark, width: 3)
                          : null,
                      boxShadow: isSelected
                          ? [
                              BoxShadow(
                                color: Color(colorVal).withOpacity(0.4),
                                blurRadius: 8,
                                spreadRadius: 2,
                              ),
                            ]
                          : null,
                    ),
                    child: isSelected
                        ? const Icon(Icons.check_rounded, color: Colors.white)
                        : null,
                  ),
                );
              }).toList(),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text(
                  'Batal',
                  style: TextStyle(color: AppColors.textMuted),
                ),
              ),
              ElevatedButton(
                onPressed: () async {
                  setState(() {
                    _listColors[listName] = currentColor;
                  });
                  Navigator.pop(ctx);
                  try {
                    await supabase
                        .from('board_lists')
                        .update({'color': currentColor})
                        .eq('board_id', widget.boardId)
                        .eq('title', listName);
                  } catch (_) {}
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                ),
                child: const Text('Simpan Warna'),
              ),
            ],
          );
        },
      ),
    );
  }

  void _showDeleteListDialog(String listName) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        shape: RoundedRectangleBorder(borderRadius: AppRadius.roundedLg),
        title: Text(
          'Hapus List?',
          style: AppTextStyles.screenTitle.copyWith(
            fontSize: 18,
            color: AppColors.error,
          ),
        ),
        content: Text(
          'List "$listName" dan semua tugas di dalamnya akan dihapus permanen.',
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
              try {
                await AppDataController.instance.deleteBoardList(
                  widget.boardId,
                  listName,
                );
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('List berhasil dihapus'),
                      backgroundColor: AppColors.primary,
                    ),
                  );
                }
              } catch (e) {
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('Gagal menghapus list: $e'),
                      backgroundColor: AppColors.error,
                    ),
                  );
                }
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.error,
              foregroundColor: Colors.white,
            ),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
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
          orElse: () => {'lists': <String>[], 'lockedLists': <String>[]},
        );
        final List<String> lists = List<String>.from(board['lists'] ?? []);
        final List<String> lockedLists = List<String>.from(
          board['lockedLists'] ?? [],
        );

        final allTasks = AppDataController.instance.tasks
            .where((t) => t['boardId'].toString() == widget.boardId)
            .toList();

        return RefreshIndicator(
          color: AppColors.primary,
          onRefresh: () async {
            final userId =
                AppDataController.instance.currentUserProfile['id']
                    ?.toString() ??
                '';
            if (userId.isNotEmpty) {
              await AppDataController.instance.loadUserBoards(userId);
            }
            await AppDataController.instance.loadTasksForBoard(widget.boardId);
            await _loadListColors();
          },
          child: ListView(
            padding: const EdgeInsets.all(20),
            physics: const AlwaysScrollableScrollPhysics(
              parent: BouncingScrollPhysics(),
            ),
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Daftar List (${lists.length})',
                    style: AppTextStyles.screenTitle.copyWith(fontSize: 18),
                  ),
                  if (widget.isManager)
                    OutlinedButton.icon(
                      onPressed: _showAddListDialog,
                      icon: const Icon(Icons.add, size: 16),
                      label: const Text(
                        'Tambah List',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.primary,
                        backgroundColor: AppColors.surface,
                        side: const BorderSide(
                          color: AppColors.primary,
                          width: 1.2,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        minimumSize: Size.zero,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              if (lists.isEmpty)
                Container(
                  padding: const EdgeInsets.all(32),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: AppRadius.roundedLg,
                    border: Border.all(color: AppColors.borderLight),
                  ),
                  child: Column(
                    children: [
                      Icon(
                        Icons.view_column_outlined,
                        size: 42,
                        color: AppColors.textMuted,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'Belum ada list di board ini',
                        style: AppTextStyles.cardTitle.copyWith(fontSize: 14),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Tambahkan kolom list untuk mengelompokkan tugas tim.',
                        textAlign: TextAlign.center,
                        style: AppTextStyles.cardSubtitle.copyWith(
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                )
              else
                ...List.generate(lists.length, (index) {
                  final listTitle = lists[index];
                  final bool isLocked = lockedLists.contains(listTitle);
                  final int taskCount = allTasks
                      .where((t) => t['listName'] == listTitle)
                      .length;

                  return Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 14,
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
                        GestureDetector(
                          onTap: () {
                            if (widget.isManager) {
                              _showOptionsModal(listTitle, index, isLocked);
                            } else {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text(
                                    'Hanya Owner/Manager board yang dapat mengelola list.',
                                  ),
                                ),
                              );
                            }
                          },
                          behavior: HitTestBehavior.opaque,
                          child: const Padding(
                            padding: EdgeInsets.only(
                              right: 14.0,
                              top: 4.0,
                              bottom: 4.0,
                            ),
                            child: Icon(
                              Icons.more_vert_rounded,
                              color: AppColors.primary,
                              size: 24,
                            ),
                          ),
                        ),
                        Container(
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            color: Color(_getListColor(listTitle, index)),
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Flexible(
                                    child: Text(
                                      listTitle,
                                      style: AppTextStyles.cardTitle.copyWith(
                                        fontSize: 14,
                                      ),
                                    ),
                                  ),
                                  if (isLocked) ...[
                                    const SizedBox(width: 6),
                                    Icon(
                                      Icons.lock_rounded,
                                      size: 14,
                                      color: AppColors.textMuted,
                                    ),
                                  ],
                                ],
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '$taskCount tugas',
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
                          size: 20,
                        ),
                      ],
                    ),
                  );
                }),
            ],
          ),
        );
      },
    );
  }
}
