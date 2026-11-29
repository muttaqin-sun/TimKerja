import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../data/app_data.dart';
import '../../../../theme/app_theme.dart';
import '../../../../widgets/attachment_viewer.dart';
import '../../task_detail_screen.dart';

class FilesTab extends StatefulWidget {
  final String boardId;
  final bool isManager;

  const FilesTab({super.key, required this.boardId, required this.isManager});

  @override
  State<FilesTab> createState() => _FilesTabState();
}

class _FilesTabState extends State<FilesTab> {
  final TextEditingController _searchCtrl = TextEditingController();
  String _searchQuery = '';
  String _selectedTypeFilter = 'Semua'; // Semua, Gambar, Dokumen, Tautan

  @override
  void initState() {
    super.initState();
    AppDataController.instance.loadTasksForBoard(widget.boardId);
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  String _detectExtLabel(String name, String type) {
    if (type == 'link') return 'link';
    if (type == 'image') return 'img';
    final lower = name.toLowerCase();
    if (lower.endsWith('.pdf')) return 'pdf';
    if (lower.endsWith('.doc') || lower.endsWith('.docx')) return 'doc';
    if (lower.endsWith('.xls') || lower.endsWith('.xlsx')) return 'xls';
    return 'file';
  }

  void _openAttachmentItem(Map<String, dynamic> item) {
    final String url = item['url']?.toString() ?? '';
    final String name = item['name']?.toString() ?? 'Lampiran';
    final String type = item['type']?.toString() ?? 'link';

    if (url.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('URL lampiran tidak tersedia')),
      );
      return;
    }

    if (type == 'image') {
      AttachmentViewer.showImage(context, url: url, fileName: name);
    } else if (type == 'file') {
      AttachmentViewer.showFile(context, url: url, fileName: name);
    } else {
      Clipboard.setData(ClipboardData(text: url));
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Tautan "$name" disalin ke clipboard'),
          backgroundColor: AppColors.primary,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: AppDataController.instance,
      builder: (context, _) {
        final boardTasks = AppDataController.instance.tasks
            .where((t) => t['boardId']?.toString() == widget.boardId)
            .toList();

        // Kumpulkan seluruh lampiran dari semua task pada board ini
        final List allAttachments = [];
        for (final t in boardTasks) {
          final String taskId = t['id']?.toString() ?? '';
          final String taskTitle = t['title']?.toString() ?? 'Tugas';
          final String listName = t['listName']?.toString() ?? '';
          final List attachments = (t['attachments'] as List?) ?? [];

          for (final att in attachments) {
            if (att is Map) {
              final String name = att['name']?.toString() ?? 'Lampiran';
              final String type = att['type']?.toString() ?? 'link';
              allAttachments.add({
                'id': att['id']?.toString() ?? '',
                'name': name,
                'url': att['url']?.toString() ?? '',
                'type': type,
                'ext': _detectExtLabel(name, type),
                'taskId': taskId,
                'taskTitle': taskTitle,
                'listName': listName,
              });
            }
          }
        }

        final int totalCount = allAttachments.length;
        final int mediaDocCount = allAttachments
            .where((a) => a['type'] == 'image' || a['type'] == 'file')
            .length;
        final int linkCount = allAttachments
            .where((a) => a['type'] == 'link')
            .length;

        // Terapkan filter kategori & pencarian
        final filteredFiles = allAttachments.where((item) {
          if (_selectedTypeFilter == 'Gambar' && item['type'] != 'image') {
            return false;
          }
          if (_selectedTypeFilter == 'Dokumen' && item['type'] != 'file') {
            return false;
          }
          if (_selectedTypeFilter == 'Tautan' && item['type'] != 'link') {
            return false;
          }
          if (_searchQuery.isNotEmpty) {
            final matchName = item['name'].toString().toLowerCase().contains(
              _searchQuery,
            );
            final matchTask = item['taskTitle']
                .toString()
                .toLowerCase()
                .contains(_searchQuery);
            return matchName || matchTask;
          }
          return true;
        }).toList();

        return RefreshIndicator(
          color: AppColors.primary,
          onRefresh: () =>
              AppDataController.instance.loadTasksForBoard(widget.boardId),
          child: ListView(
            padding: const EdgeInsets.all(20),
            physics: const AlwaysScrollableScrollPhysics(
              parent: BouncingScrollPhysics(),
            ),
            children: [
              // 1. KARTU RINGKASAN LAMPIRAN BOARD
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: AppRadius.roundedLg,
                  border: Border.all(color: AppColors.borderLight, width: 1.2),
                  boxShadow: const [AppShadows.card],
                ),
                child: Row(
                  children: [
                    Container(
                      width: 54,
                      height: 54,
                      decoration: BoxDecoration(
                        color: AppColors.primarySurface,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.folder_special_rounded,
                        color: AppColors.primary,
                        size: 28,
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Pusat Berkas & Lampiran',
                            style: AppTextStyles.cardTitle.copyWith(
                              fontSize: 14,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              _buildStorageStat(
                                Icons.inventory_2_outlined,
                                '$totalCount',
                                'Total Item',
                              ),
                              _buildStorageStat(
                                Icons.insert_drive_file_outlined,
                                '$mediaDocCount',
                                'File & Foto',
                              ),
                              _buildStorageStat(
                                Icons.link_rounded,
                                '$linkCount',
                                'Tautan',
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // 2. SEARCH BAR
              TextField(
                controller: _searchCtrl,
                onChanged: (val) {
                  setState(() => _searchQuery = val.trim().toLowerCase());
                },
                style: AppTextStyles.inputText.copyWith(fontSize: 13),
                decoration: InputDecoration(
                  hintText: 'Cari nama file, gambar, atau judul tugas...',
                  hintStyle: TextStyle(
                    color: AppColors.textMuted,
                    fontSize: 13,
                  ),
                  prefixIcon: Icon(
                    Icons.search_rounded,
                    color: AppColors.textMuted,
                    size: 18,
                  ),
                  suffixIcon: _searchQuery.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.close_rounded, size: 18),
                          onPressed: () {
                            _searchCtrl.clear();
                            setState(() => _searchQuery = '');
                          },
                        )
                      : null,
                  filled: true,
                  fillColor: AppColors.surface,
                  contentPadding: const EdgeInsets.symmetric(vertical: 10),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: AppColors.borderLight),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: AppColors.borderLight),
                  ),
                ),
              ),
              const SizedBox(height: 12),

              // 3. FILTER KATEGORI LAMPIRAN
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                child: Row(
                  children: ['Semua', 'Gambar', 'Dokumen', 'Tautan'].map((
                    category,
                  ) {
                    final bool isSelected = _selectedTypeFilter == category;
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(category),
                        selected: isSelected,
                        onSelected: (_) {
                          setState(() => _selectedTypeFilter = category);
                        },
                        selectedColor: AppColors.primary,
                        backgroundColor: AppColors.surface,
                        labelStyle: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: isSelected
                              ? Colors.white
                              : AppColors.textSecondary,
                        ),
                        side: BorderSide(
                          color: isSelected
                              ? AppColors.primary
                              : AppColors.borderLight,
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ),
              const SizedBox(height: 20),

              // 4. DAFTAR BERKAS TERAGREGASI DARI TASK
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Lampiran Tugas (${filteredFiles.length})',
                    style: AppTextStyles.sectionTitle.copyWith(fontSize: 15),
                  ),
                  Text(
                    'Otomatis dari Task',
                    style: AppTextStyles.cardSubtitle.copyWith(fontSize: 11),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              if (filteredFiles.isEmpty)
                Container(
                  padding: const EdgeInsets.all(28),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: AppRadius.roundedLg,
                    border: Border.all(
                      color: AppColors.borderLight,
                      width: 1.2,
                    ),
                  ),
                  child: Column(
                    children: [
                      Icon(
                        Icons.folder_off_outlined,
                        size: 40,
                        color: AppColors.textMuted,
                      ),
                      const SizedBox(height: 10),
                      Text(
                        'Belum ada berkas atau lampiran',
                        style: AppTextStyles.cardTitle.copyWith(fontSize: 14),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Lampiran foto, dokumen, atau tautan yang diunggah di detail tugas akan otomatis terkumpul di sini.',
                        textAlign: TextAlign.center,
                        style: AppTextStyles.cardSubtitle.copyWith(
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                )
              else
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
                    children: List.generate(filteredFiles.length, (index) {
                      final file = filteredFiles[index];
                      return Column(
                        children: [
                          _buildFileItem(
                            item: file,
                            onTap: () => _openAttachmentItem(file),
                            onOpenTask: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => TaskDetailScreen(
                                    taskId: file['taskId'].toString(),
                                  ),
                                ),
                              );
                            },
                          ),
                          if (index < filteredFiles.length - 1)
                            Divider(
                              height: 1,
                              color: AppColors.borderLight,
                              indent: 16,
                              endIndent: 16,
                            ),
                        ],
                      );
                    }),
                  ),
                ),
              const SizedBox(height: 40),
            ],
          ),
        );
      },
    );
  }

  Widget _buildStorageStat(IconData icon, String value, String label) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: 14, color: AppColors.primary),
            const SizedBox(width: 4),
            Text(value, style: AppTextStyles.cardTitle.copyWith(fontSize: 13)),
          ],
        ),
        const SizedBox(height: 2),
        Text(label, style: AppTextStyles.cardSubtitle.copyWith(fontSize: 10)),
      ],
    );
  }

  Widget _buildFileItem({
    required Map<String, dynamic> item,
    required VoidCallback onTap,
    required VoidCallback onOpenTask,
  }) {
    final String name = item['name']?.toString() ?? 'Lampiran';
    final String taskTitle = item['taskTitle']?.toString() ?? 'Tugas';
    final String listName = item['listName']?.toString() ?? '';
    final String ext = item['ext']?.toString() ?? 'file';

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            _getFileTypeIcon(ext),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    style: AppTextStyles.cardTitle.copyWith(fontSize: 13),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    listName.isNotEmpty
                        ? 'Tugas: $taskTitle ($listName)'
                        : 'Tugas: $taskTitle',
                    style: AppTextStyles.cardSubtitle.copyWith(fontSize: 11),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            IconButton(
              tooltip: 'Buka Tugas Terkait',
              icon: const Icon(
                Icons.open_in_new_rounded,
                color: AppColors.primary,
                size: 18,
              ),
              onPressed: onOpenTask,
            ),
          ],
        ),
      ),
    );
  }

  Widget _getFileTypeIcon(String ext) {
    Color bgColor;
    String label = '';
    IconData? icon;

    switch (ext) {
      case 'pdf':
        bgColor = const Color(0xFFEF4444);
        label = 'PDF';
        break;
      case 'doc':
        bgColor = const Color(0xFF3B82F6);
        label = 'DOC';
        break;
      case 'xls':
        bgColor = const Color(0xFF10B981);
        label = 'XLS';
        break;
      case 'img':
        bgColor = const Color(0xFF8B5CF6);
        icon = Icons.image_rounded;
        break;
      case 'link':
        bgColor = const Color(0xFF0EA5E9);
        icon = Icons.link_rounded;
        break;
      default:
        bgColor = AppColors.primary;
        icon = Icons.insert_drive_file_rounded;
    }

    return Container(
      width: 38,
      height: 38,
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Center(
        child: icon != null
            ? Icon(icon, color: Colors.white, size: 20)
            : Text(
                label,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                ),
              ),
      ),
    );
  }
}
