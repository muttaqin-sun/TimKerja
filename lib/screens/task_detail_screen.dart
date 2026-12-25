import 'package:flutter/material.dart';

import '../data/app_data.dart';
import '../theme/app_theme.dart';

import 'dart:io';
import 'dart:async';

import '../widgets/upload_progress_card.dart';
import '../widgets/attachment_viewer.dart';
import '../widgets/mention_suggestion_box.dart';

import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:file_picker/file_picker.dart';

class TaskDetailScreen extends StatefulWidget {
  final String taskId;
  const TaskDetailScreen({super.key, required this.taskId});

  @override
  State<TaskDetailScreen> createState() => _TaskDetailScreenState();
}

class _TaskDetailScreenState extends State<TaskDetailScreen>
    with WidgetsBindingObserver {
  late TextEditingController _descCtrl;
  final TextEditingController _subtaskCtrl = TextEditingController();
  final TextEditingController _commentCtrl = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  final FocusNode _descFocusNode = FocusNode();
  final FocusNode _subtaskFocusNode = FocusNode();
  bool _isEditingDesc = false;
  String _tempDescValue = '';

  UploadStatus _uploadStatus = UploadStatus.idle;
  double _uploadProgress = 0.0;
  String _uploadingFileName = '';
  String? _uploadErrorMsg;
  bool _isDeletingTask = false;

  String _coverSize = 'header';

  final List<Color> _coverColors = const [
    Color(0xFF61BD4F),
    Color(0xFFF2D600),
    Color(0xFFFF9F1A),
    Color(0xFFEB5A46),
    Color(0xFFC377E0),
    Color(0xFF0079BF),
    Color(0xFF00C2E0),
    Color(0xFF51E898),
    Color(0xFFFF78CB),
    Color(0xFF344563),
  ];

  String? _commentMentionQuery;

  // Dipakai untuk mendeteksi keyboard yang ditutup lewat tombol back HP.
  double _lastViewInsetBottom = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _lastViewInsetBottom =
        WidgetsBinding
            .instance
            .platformDispatcher
            .implicitView
            ?.viewInsets
            .bottom ??
        0;
    final task = AppDataController.instance.tasks.firstWhere(
      (t) => t['id'] == widget.taskId,
      orElse: () => <String, dynamic>{},
    );
    _tempDescValue = task['desc'] ?? '';
    _coverSize = task['coverSize']?.toString() ?? 'header';
    _descCtrl = TextEditingController(text: _tempDescValue);

    _descFocusNode.addListener(() {
      setState(() {
        _isEditingDesc = _descFocusNode.hasFocus;
      });
    });
    _commentCtrl.addListener(() {
      final q = MentionHelper.getActiveMentionQuery(_commentCtrl);
      if (q != _commentMentionQuery && mounted) {
        setState(() => _commentMentionQuery = q);
      }
    });
    // Sembunyikan composer komentar saat pengguna mengetik subtask agar
    // keyboard tidak mendorong composer naik dan menutupi kolom subtask.
    _subtaskFocusNode.addListener(() {
      if (mounted) setState(() {});
    });
    // Tarik data lampiran terbaru dari Supabase saat halaman detail dibuka
    AppDataController.instance.loadTaskAttachments(widget.taskId);
  }

  @override
  void didChangeMetrics() {
    super.didChangeMetrics();
    if (!mounted) return;

    final double bottomInset =
        WidgetsBinding
            .instance
            .platformDispatcher
            .implicitView
            ?.viewInsets
            .bottom ??
        0;
    final bool keyboardWasVisible = _lastViewInsetBottom > 0;
    _lastViewInsetBottom = bottomInset;

    // Tombol back Android hanya menyembunyikan keyboard tanpa melepas fokus
    // TextField. Tanpa ini, composer komentar tetap tersembunyi dan cursor
    // masih menempel di kolom subtask. Saat keyboard tertutup, lepas fokus
    // subtask agar composer kembali muncul dan cursor hilang.
    if (keyboardWasVisible && bottomInset == 0 && _subtaskFocusNode.hasFocus) {
      _subtaskFocusNode.unfocus();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _descCtrl.dispose();
    _subtaskCtrl.dispose();
    _commentCtrl.dispose();
    _descFocusNode.dispose();
    _subtaskFocusNode.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _saveDescription() {
    AppDataController.instance.updateTaskDesc(widget.taskId, _descCtrl.text);
    setState(() {
      _tempDescValue = _descCtrl.text;
      _isEditingDesc = false;
    });
    _descFocusNode.unfocus();
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Deskripsi disimpan'),
        backgroundColor: AppColors.primary,
      ),
    );
  }

  void _cancelDescriptionEdit() {
    setState(() {
      _descCtrl.text = _tempDescValue;
      _isEditingDesc = false;
    });
    _descFocusNode.unfocus();
  }

  void _addSubtask() {
    if (_subtaskCtrl.text.trim().isNotEmpty) {
      AppDataController.instance.addSubtask(
        widget.taskId,
        _subtaskCtrl.text.trim(),
      );
      _subtaskCtrl.clear();
    }
  }

  void _addComment() async {
    final text = _commentCtrl.text.trim();
    if (text.isEmpty) return;

    final task = AppDataController.instance.tasks.firstWhere(
      (t) => t['id'] == widget.taskId,
      orElse: () => <String, dynamic>{},
    );
    final String boardId = task['boardId']?.toString() ?? '';
    final String taskTitle = task['title']?.toString() ?? 'Tugas';

    AppDataController.instance.addComment(widget.taskId, text);
    _commentCtrl.clear();
    setState(() => _commentMentionQuery = null);
    FocusScope.of(context).unfocus();

    if (boardId.isNotEmpty) {
      await AppDataController.instance.processMentionsAndNotify(
        boardId: boardId,
        contentText: text,
        contextLabel: 'Task "$taskTitle"',
        referenceId: widget.taskId,
      );
    }

    // Auto-scroll ke komentar paling bawah
    Future.delayed(const Duration(milliseconds: 300), () {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 350),
          curve: Curves.easeOutCubic,
        );
      }
    });
  }

  Future<void> _pickPhotoFromCamera() async {
    final picker = ImagePicker();
    final XFile? photo = await picker.pickImage(
      source: ImageSource.camera,
      imageQuality: 80,
    );
    if (photo == null) return;

    setState(() {
      _uploadStatus = UploadStatus.uploading;
      _uploadProgress = 0.1;
      _uploadingFileName = photo.name;
      _uploadErrorMsg = null;
    });

    final timer = Timer.periodic(const Duration(milliseconds: 200), (t) {
      if (!mounted || _uploadStatus != UploadStatus.uploading) {
        t.cancel();
        return;
      }
      setState(() {
        if (_uploadProgress < 0.88) {
          _uploadProgress += 0.08;
        }
      });
    });

    try {
      await AppDataController.instance.uploadTaskFileAttachment(
        widget.taskId,
        file: File(photo.path),
        fileName: photo.name,
        type: 'image',
      );
      timer.cancel();
      if (mounted) {
        setState(() {
          _uploadProgress = 1.0;
          _uploadStatus = UploadStatus.success;
        });
        Future.delayed(const Duration(seconds: 2), () {
          if (mounted && _uploadStatus == UploadStatus.success) {
            setState(() => _uploadStatus = UploadStatus.idle);
          }
        });
      }
    } catch (e) {
      timer.cancel();
      if (mounted) {
        setState(() {
          _uploadStatus = UploadStatus.error;
          _uploadErrorMsg = 'Gagal mengunggah foto';
        });
      }
    }
  }

  Future<void> _pickDocumentFile() async {
    final result = await FilePicker.pickFiles();
    if (result.isEmpty || result.single.path == null) return;

    final picked = result.single;
    final String ext = (picked.extension ?? '').toLowerCase();
    final bool isImg = ['jpg', 'jpeg', 'png', 'webp'].contains(ext);

    setState(() {
      _uploadStatus = UploadStatus.uploading;
      _uploadProgress = 0.1;
      _uploadingFileName = picked.name;
      _uploadErrorMsg = null;
    });

    // Simulasi kenaikan bertahap 10% -> 88% selama proses upload berlangsung
    final timer = Timer.periodic(const Duration(milliseconds: 200), (t) {
      if (!mounted || _uploadStatus != UploadStatus.uploading) {
        t.cancel();
        return;
      }
      setState(() {
        if (_uploadProgress < 0.88) {
          _uploadProgress += 0.08;
        }
      });
    });

    try {
      await AppDataController.instance.uploadTaskFileAttachment(
        widget.taskId,
        file: File(picked.path!),
        fileName: picked.name,
        type: isImg ? 'image' : 'file',
      );
      timer.cancel();
      if (mounted) {
        setState(() {
          _uploadProgress = 1.0;
          _uploadStatus = UploadStatus.success;
        });
        // Sembunyikan kartu setelah 2 detik menampilkan animasi centang sukses
        Future.delayed(const Duration(seconds: 2), () {
          if (mounted && _uploadStatus == UploadStatus.success) {
            setState(() => _uploadStatus = UploadStatus.idle);
          }
        });
      }
    } catch (e) {
      timer.cancel();
      if (mounted) {
        setState(() {
          _uploadStatus = UploadStatus.error;
          _uploadErrorMsg = 'Gagal mengunggah berkas';
        });
      }
    }
  }

  void _showAttachLinkDialog({String initialUrl = ''}) {
    final urlCtrl = TextEditingController(text: initialUrl);
    final nameCtrl = TextEditingController();

    showDialog(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: AppColors.surface,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          contentPadding: const EdgeInsets.fromLTRB(24, 20, 24, 8),
          title: Text(
            'Attach a link',
            style: AppTextStyles.cardTitle.copyWith(fontSize: 18),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                color: AppColors.surfaceMuted,
                child: TextField(
                  controller: urlCtrl,
                  style: AppTextStyles.inputText.copyWith(fontSize: 14),
                  decoration: InputDecoration(
                    labelText: 'Paste any link here...',
                    labelStyle: TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 12,
                    ),
                    border: InputBorder.none,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Container(
                color: AppColors.surfaceMuted,
                child: TextField(
                  controller: nameCtrl,
                  style: AppTextStyles.inputText.copyWith(fontSize: 14),
                  decoration: InputDecoration(
                    hintText: 'Link name (optional)',
                    hintStyle: TextStyle(
                      color: AppColors.textMuted,
                      fontSize: 14,
                    ),
                    border: InputBorder.none,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 12,
                    ),
                  ),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text(
                'CANCEL',
                style: TextStyle(
                  color: Colors.red,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            TextButton(
              onPressed: () async {
                final url = urlCtrl.text.trim();
                if (url.isEmpty) return;
                final title = nameCtrl.text.trim().isNotEmpty
                    ? nameCtrl.text.trim()
                    : url;
                Navigator.pop(dialogContext);

                try {
                  await AppDataController.instance.addTaskLinkAttachment(
                    widget.taskId,
                    name: title,
                    url: url,
                  );
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Tautan ditambahkan'),
                        backgroundColor: AppColors.primary,
                      ),
                    );
                  }
                } catch (e) {
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('Gagal menyimpan tautan: $e'),
                        backgroundColor: AppColors.error,
                      ),
                    );
                  }
                }
              },
              child: const Text(
                'OK',
                style: TextStyle(
                  color: Colors.blue,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  void _showAttachmentBottomSheet() {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Container(
                  width: 32,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.border,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(height: 16),
                ListTile(
                  leading: Icon(
                    Icons.camera_alt_outlined,
                    color: AppColors.textPrimary,
                    size: 24,
                  ),
                  title: Text(
                    'Take photo',
                    style: AppTextStyles.cardTitle.copyWith(
                      fontSize: 15,
                      fontWeight: FontWeight.normal,
                    ),
                  ),
                  onTap: () {
                    Navigator.pop(sheetContext);
                    _pickPhotoFromCamera();
                  },
                ),
                ListTile(
                  leading: Icon(
                    Icons.attach_file_rounded,
                    color: AppColors.textPrimary,
                    size: 24,
                  ),
                  title: Text(
                    'File',
                    style: AppTextStyles.cardTitle.copyWith(
                      fontSize: 15,
                      fontWeight: FontWeight.normal,
                    ),
                  ),
                  onTap: () {
                    Navigator.pop(sheetContext);
                    _pickDocumentFile();
                  },
                ),
                ListTile(
                  leading: Icon(
                    Icons.content_paste_rounded,
                    color: AppColors.textPrimary,
                    size: 24,
                  ),
                  title: Text(
                    'Clipboard',
                    style: AppTextStyles.cardTitle.copyWith(
                      fontSize: 15,
                      fontWeight: FontWeight.normal,
                    ),
                  ),
                  onTap: () async {
                    Navigator.pop(sheetContext);
                    final clipData = await Clipboard.getData(
                      Clipboard.kTextPlain,
                    );
                    _showAttachLinkDialog(initialUrl: clipData?.text ?? '');
                  },
                ),
                ListTile(
                  leading: Icon(
                    Icons.open_in_new_rounded,
                    color: AppColors.textPrimary,
                    size: 24,
                  ),
                  title: Text(
                    'Attach a link',
                    style: AppTextStyles.cardTitle.copyWith(
                      fontSize: 15,
                      fontWeight: FontWeight.normal,
                    ),
                  ),
                  onTap: () {
                    Navigator.pop(sheetContext);
                    _showAttachLinkDialog();
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _showLockedSnackBar() {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'Tugas terkunci karena telah melewati batas waktu. Hubungi Manager untuk memperpanjang tenggat waktu.',
        ),
        backgroundColor: AppColors.error,
      ),
    );
  }

  void _showEditPermissionSnackBar() {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'Anda tidak memiliki izin mengedit task di board ini. Hubungi Owner/Manager board.',
        ),
        backgroundColor: AppColors.error,
      ),
    );
  }

  Future<void> _confirmDeleteTask(Map<String, dynamic> task) async {
    if (_isDeletingTask) return;

    final String taskTitle = task['title']?.toString() ?? 'Tugas';
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        shape: RoundedRectangleBorder(borderRadius: AppRadius.roundedLg),
        title: Text(
          'Hapus Task?',
          style: AppTextStyles.screenTitle.copyWith(fontSize: 18),
        ),
        content: Text(
          'Task "$taskTitle" beserta subtask, komentar, dan lampirannya akan dihapus permanen. Tindakan ini tidak dapat dibatalkan.',
          style: AppTextStyles.cardSubtitle.copyWith(fontSize: 13),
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
            child: const Text('Hapus'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;
    setState(() => _isDeletingTask = true);
    final messenger = ScaffoldMessenger.of(context);

    final success = await AppDataController.instance.deleteTask(widget.taskId);
    if (!mounted) return;
    setState(() => _isDeletingTask = false);

    if (success) {
      Navigator.of(context).pop();
      messenger.showSnackBar(
        SnackBar(
          content: Text('Task "$taskTitle" berhasil dihapus permanen.'),
          backgroundColor: AppColors.primary,
        ),
      );
    } else {
      messenger.showSnackBar(
        const SnackBar(
          content: Text(
            'Gagal menghapus task. Pastikan Anda memiliki izin menghapus card di board ini.',
          ),
          backgroundColor: AppColors.error,
        ),
      );
    }
  }

  void _showRevisionDialog() {
    final noteCtrl = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(
          'Minta Revisi Tugas',
          style: AppTextStyles.cardTitle.copyWith(fontSize: 17),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Tugas akan dikembalikan ke status In Progress. Berikan catatan perbaikan untuk anggota:',
              style: AppTextStyles.cardSubtitle.copyWith(fontSize: 12),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: noteCtrl,
              maxLines: 3,
              style: AppTextStyles.inputText.copyWith(fontSize: 13),
              decoration: InputDecoration(
                hintText: 'Contoh: Tolong lengkapi lampiran bukti pengujian...',
                hintStyle: AppTextStyles.cardSubtitle.copyWith(fontSize: 12),
                filled: true,
                fillColor: AppColors.surfaceMuted,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text(
              'Batal',
              style: TextStyle(color: Colors.grey, fontWeight: FontWeight.bold),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () async {
              Navigator.pop(ctx);
              await AppDataController.instance.reviewTaskDecision(
                taskId: widget.taskId,
                isApproved: false,
                reviewNote: noteCtrl.text,
              );
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Permintaan revisi dikirim ke anggota'),
                    backgroundColor: AppColors.warning,
                  ),
                );
              }
            },
            child: const Text(
              'Kirim Revisi',
              style: TextStyle(color: Colors.white),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFauxDropdown({
    required String text,
    required List<String> items,
    required Function(String) onSelected,
  }) {
    return PopupMenuButton<String>(
      onSelected: onSelected,
      color: AppColors.surface,
      itemBuilder: (context) {
        return items
            .map(
              (item) => PopupMenuItem(
                value: item,
                child: Text(
                  item,
                  style: AppTextStyles.inputText.copyWith(fontSize: 14),
                ),
              ),
            )
            .toList();
      },
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(color: AppColors.border, width: 1.5),
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                text,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.inputText.copyWith(fontSize: 14),
              ),
            ),
            Icon(Icons.arrow_drop_down, size: 20, color: AppColors.textMuted),
          ],
        ),
      ),
    );
  }

  String _formatAbsoluteDate(DateTime dt) => "${dt.day}/${dt.month}/${dt.year}";

  String _formatAbsoluteTime(DateTime dt) =>
      "${dt.hour.toString().padLeft(2, '0')}.${dt.minute.toString().padLeft(2, '0')}";

  /// Mengonversi pilihan dropdown tanggal & waktu menjadi nilai kalender absolut
  Map<String, String> _resolvePresetDateTime({
    required String selectedDateOption,
    required String currentTimeText,
  }) {
    final now = DateTime.now();
    DateTime targetDate = now;
    String resolvedTime = currentTimeText;

    if (selectedDateOption == 'Hari ini') {
      targetDate = now;
    } else if (selectedDateOption == 'Besok') {
      // Tepat +24 jam dari saat pilihan ditekan
      targetDate = now.add(const Duration(days: 1));
      if (resolvedTime == 'Waktu' || resolvedTime.isEmpty) {
        resolvedTime = _formatAbsoluteTime(targetDate);
      }
    } else if (selectedDateOption == 'Minggu Depan') {
      // Tepat 7 x 24 jam (1 minggu penuh) dari saat pilihan ditekan
      targetDate = now.add(const Duration(days: 7));
      if (resolvedTime == 'Waktu' || resolvedTime.isEmpty) {
        resolvedTime = _formatAbsoluteTime(targetDate);
      }
    }

    return {'date': _formatAbsoluteDate(targetDate), 'time': resolvedTime};
  }

  String _resolvePresetTime(String selectedTimeOption) {
    switch (selectedTimeOption) {
      case 'Pagi':
        return '09.00';
      case 'Siang':
        return '12.00';
      case 'Sore':
        return '15.00';
      case 'Malam':
        return '20.00';
      default:
        return selectedTimeOption;
    }
  }

  void _showStartDateDialog(Map<String, dynamic> task) {
    String localDateText = task['startDate'] ?? "Tanggal";
    String localTimeText = task['startTime'] ?? "Waktu";

    showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return AlertDialog(
              backgroundColor: AppColors.surface,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(4),
              ),
              contentPadding: const EdgeInsets.fromLTRB(24, 20, 24, 8),
              title: Text(
                'Start date',
                style: AppTextStyles.cardTitle.copyWith(fontSize: 18),
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Expanded(
                        flex: 5,
                        child: _buildFauxDropdown(
                          text: localDateText,
                          items: [
                            'Hari ini',
                            'Besok',
                            'Minggu Depan',
                            'Pilih tanggal...',
                          ],
                          onSelected: (val) async {
                            if (val == 'Pilih tanggal...') {
                              final date = await showDatePicker(
                                context: context,
                                initialDate: DateTime.now(),
                                firstDate: DateTime(2000),
                                lastDate: DateTime(2100),
                              );
                              if (date != null) {
                                setModalState(
                                  () =>
                                      localDateText = _formatAbsoluteDate(date),
                                );
                              }
                            } else {
                              final resolved = _resolvePresetDateTime(
                                selectedDateOption: val,
                                currentTimeText: localTimeText,
                              );
                              setModalState(() {
                                localDateText = resolved['date']!;
                                localTimeText = resolved['time']!;
                              });
                            }
                          },
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        flex: 4,
                        child: _buildFauxDropdown(
                          text: localTimeText,
                          items: [
                            'Pagi',
                            'Siang',
                            'Sore',
                            'Malam',
                            'Pilih waktu...',
                          ],
                          onSelected: (val) async {
                            if (val == 'Pilih waktu...') {
                              final time = await showTimePicker(
                                context: context,
                                initialTime: TimeOfDay.now(),
                              );
                              if (time != null) {
                                setModalState(
                                  () => localTimeText =
                                      "${time.hour.toString().padLeft(2, '0')}.${time.minute.toString().padLeft(2, '0')}",
                                );
                              }
                            } else {
                              setModalState(
                                () => localTimeText = _resolvePresetTime(val),
                              );
                            }
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      GestureDetector(
                        onTap: () => setModalState(() {
                          localDateText = "Tanggal";
                          localTimeText = "Waktu";
                        }),
                        child: Icon(
                          Icons.close_rounded,
                          size: 20,
                          color: AppColors.textMuted,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text(
                    'CANCEL',
                    style: TextStyle(
                      color: Colors.blue,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: () {
                    // Pastikan jika masih ada label relatif lama, dikonversi sebelum simpan
                    if (localDateText == 'Hari ini' ||
                        localDateText == 'Besok' ||
                        localDateText == 'Minggu Depan') {
                      final resolved = _resolvePresetDateTime(
                        selectedDateOption: localDateText,
                        currentTimeText: localTimeText,
                      );
                      localDateText = resolved['date']!;
                      localTimeText = resolved['time']!;
                    }
                    localTimeText = _resolvePresetTime(localTimeText);

                    AppDataController.instance.setTaskStartDate(
                      widget.taskId,
                      localDateText,
                      localTimeText,
                    );
                    Navigator.pop(context);
                  },
                  child: const Text(
                    'DONE',
                    style: TextStyle(
                      color: Colors.blue,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  void _showDueDateDialog(Map<String, dynamic> task) {
    String localDateText = task['dueDate'] ?? "Tanggal";
    String localTimeText = task['dueTime'] ?? "Waktu";
    String localReminder = task['reminder'] ?? "1 hari sebelumnya";
    bool localAddMe = task['addMeToCard'] ?? false;
    bool isSaving = false;
    String? errorText;

    final String currentUserId =
        AppDataController.instance.currentUserProfile['id']?.toString() ?? '';
    final List taskMembers = (task['members'] as List?) ?? const [];
    final bool isAlreadyMember =
        currentUserId.isNotEmpty &&
        taskMembers.any(
          (m) => m is Map && m['userId']?.toString() == currentUserId,
        );

    showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return AlertDialog(
              backgroundColor: AppColors.surface,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(4),
              ),
              contentPadding: const EdgeInsets.fromLTRB(24, 20, 24, 8),
              title: Text(
                'Due date',
                style: AppTextStyles.cardTitle.copyWith(fontSize: 18),
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        flex: 5,
                        child: _buildFauxDropdown(
                          text: localDateText,
                          items: [
                            'Hari ini',
                            'Besok',
                            'Minggu Depan',
                            'Pilih tanggal...',
                          ],
                          onSelected: (val) async {
                            if (val == 'Pilih tanggal...') {
                              final date = await showDatePicker(
                                context: context,
                                initialDate: DateTime.now(),
                                firstDate: DateTime(2000),
                                lastDate: DateTime(2100),
                              );
                              if (date != null) {
                                setModalState(
                                  () =>
                                      localDateText = _formatAbsoluteDate(date),
                                );
                              }
                            } else {
                              final resolved = _resolvePresetDateTime(
                                selectedDateOption: val,
                                currentTimeText: localTimeText,
                              );
                              setModalState(() {
                                localDateText = resolved['date']!;
                                localTimeText = resolved['time']!;
                              });
                            }
                          },
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        flex: 4,
                        child: _buildFauxDropdown(
                          text: localTimeText,
                          items: [
                            'Pagi',
                            'Siang',
                            'Sore',
                            'Malam',
                            'Pilih waktu...',
                          ],
                          onSelected: (val) async {
                            if (val == 'Pilih waktu...') {
                              final time = await showTimePicker(
                                context: context,
                                initialTime: TimeOfDay.now(),
                              );
                              if (time != null) {
                                setModalState(
                                  () => localTimeText =
                                      "${time.hour.toString().padLeft(2, '0')}.${time.minute.toString().padLeft(2, '0')}",
                                );
                              }
                            } else {
                              setModalState(
                                () => localTimeText = _resolvePresetTime(val),
                              );
                            }
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      GestureDetector(
                        onTap: () => setModalState(() {
                          localDateText = "Tanggal";
                          localTimeText = "Waktu";
                        }),
                        child: Icon(
                          Icons.close_rounded,
                          size: 20,
                          color: AppColors.textMuted,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  Text(
                    'Set reminder',
                    style: AppTextStyles.cardSubtitle.copyWith(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Expanded(
                        child: _buildFauxDropdown(
                          text: localReminder,
                          items: [
                            'Pada saat tenggat waktu',
                            '15 menit sebelumnya',
                            '1 jam sebelumnya',
                            '1 hari sebelumnya',
                          ],
                          onSelected: (val) =>
                              setModalState(() => localReminder = val),
                        ),
                      ),
                      const SizedBox(width: 28),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Reminders are only sent to members and watchers of the card.',
                    style: AppTextStyles.cardSubtitle.copyWith(fontSize: 12),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Add me to the card',
                        style: AppTextStyles.inputText.copyWith(fontSize: 14),
                      ),
                      SizedBox(
                        height: 24,
                        width: 24,
                        child: Checkbox(
                          value: isAlreadyMember ? true : localAddMe,
                          activeColor: Colors.blue,
                          onChanged: isAlreadyMember || isSaving
                              ? null
                              : (val) => setModalState(
                                  () => localAddMe = val ?? false,
                                ),
                        ),
                      ),
                    ],
                  ),
                  if (isAlreadyMember)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        'You are already on this card.',
                        style: AppTextStyles.cardSubtitle.copyWith(
                          fontSize: 11,
                        ),
                      ),
                    ),
                  if (errorText != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(
                        errorText!,
                        style: AppTextStyles.cardSubtitle.copyWith(
                          fontSize: 12,
                          color: AppColors.error,
                        ),
                      ),
                    ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: isSaving ? null : () => Navigator.pop(context),
                  child: const Text(
                    'CANCEL',
                    style: TextStyle(
                      color: Colors.blue,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: isSaving
                      ? null
                      : () async {
                          if (localDateText == 'Hari ini' ||
                              localDateText == 'Besok' ||
                              localDateText == 'Minggu Depan') {
                            final resolved = _resolvePresetDateTime(
                              selectedDateOption: localDateText,
                              currentTimeText: localTimeText,
                            );
                            localDateText = resolved['date']!;
                            localTimeText = resolved['time']!;
                          }
                          localTimeText = _resolvePresetTime(localTimeText);

                          setModalState(() {
                            isSaving = true;
                            errorText = null;
                          });
                          final navigator = Navigator.of(context);
                          final messenger = ScaffoldMessenger.of(this.context);
                          final shouldAddSelf = localAddMe && !isAlreadyMember;

                          final result = await AppDataController.instance
                              .setTaskDueDate(
                                widget.taskId,
                                localDateText,
                                localTimeText,
                                localReminder,
                                localAddMe,
                              );
                          if (!mounted || !context.mounted) return;

                          if (result == TaskDueDateUpdateResult.failed) {
                            setModalState(() {
                              isSaving = false;
                              errorText =
                                  'Failed to save schedule. Please try again.';
                            });
                            return;
                          }

                          navigator.pop();
                          if (result ==
                              TaskDueDateUpdateResult.successAddSelfFailed) {
                            messenger.showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'Jadwal tersimpan, tetapi gagal menambahkan Anda ke kartu. Coba lagi atau hubungi Manager.',
                                ),
                                backgroundColor: AppColors.warning,
                              ),
                            );
                          } else if (shouldAddSelf) {
                            messenger.showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'Jadwal disimpan dan Anda ditambahkan ke kartu.',
                                ),
                                backgroundColor: AppColors.primary,
                              ),
                            );
                          }
                        },
                  child: isSaving
                      ? const SizedBox(
                          height: 16,
                          width: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.blue,
                          ),
                        )
                      : const Text(
                          'DONE',
                          style: TextStyle(
                            color: Colors.blue,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  void _showCoverSettingsModal(Map<String, dynamic> task) {
    int? modalColorVal = task['coverColor'] != null
        ? int.tryParse(task['coverColor'].toString())
        : null;
    String modalSize = task['coverSize']?.toString() ?? _coverSize;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (sheetCtx) {
        final double bottomNavPadding = MediaQuery.of(sheetCtx)
            .viewPadding
            .bottom;

        return StatefulBuilder(
          builder: (modalCtx, setModalState) {
            final Color? currentColor = modalColorVal != null
                ? Color(modalColorVal!)
                : null;

            return SafeArea(
              top: false,
              child: Stack(
                children: [
                  // Aksen daun mint lembut di pojok kanan bawah
                  Positioned(
                    right: -24,
                    bottom: -24,
                    child: IgnorePointer(
                      child: Container(
                        width: 145,
                        height: 145,
                        decoration: BoxDecoration(
                          color: AppColors.primary.withOpacity(0.07),
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
                  ),
                  Padding(
                    padding: EdgeInsets.fromLTRB(
                      20,
                      12,
                      20,
                      bottomNavPadding + 24,
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Handle bar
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
                        const SizedBox(height: 10),

                        // Header: X | Cover Settings | Hapus (Merah)
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            IconButton(
                              icon: Icon(
                                Icons.close_rounded,
                                color: AppColors.textPrimary,
                              ),
                              onPressed: () => Navigator.pop(sheetCtx),
                            ),
                            Text(
                              'Cover Settings',
                              style: AppTextStyles.screenTitle.copyWith(
                                fontSize: 18,
                              ),
                            ),
                            IconButton(
                              tooltip: 'Hapus Cover',
                              icon: const Icon(
                                Icons.delete_outline_rounded,
                                color: AppColors.error,
                              ),
                              onPressed: () {
                                setModalState(() {
                                  modalColorVal = null;
                                  modalSize = 'header';
                                });
                                setState(() {
                                  _coverSize = 'header';
                                });
                                AppDataController.instance.setTaskCover(
                                  widget.taskId,
                                  null,
                                );
                                Navigator.pop(sheetCtx);
                              },
                            ),
                          ],
                        ),
                        const Divider(height: 16),
                        const SizedBox(height: 8),

                        // Bagian 1: Ukuran
                        Row(
                          children: [
                            Icon(
                              Icons.open_in_full_rounded,
                              size: 18,
                              color: AppColors.textPrimary,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              'Ukuran',
                              style: AppTextStyles.sectionTitle.copyWith(
                                fontSize: 15,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: _buildSizePreviewOption(
                                isSelected: modalSize == 'header',
                                isLarge: false,
                                previewColor: currentColor ?? AppColors.primary,
                                onTap: () {
                                  setModalState(() => modalSize = 'header');
                                  setState(() => _coverSize = 'header');
                                  if (currentColor != null) {
                                    AppDataController.instance.setTaskCover(
                                      widget.taskId,
                                      currentColor,
                                      size: 'header',
                                    );
                                  }
                                },
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: _buildSizePreviewOption(
                                isSelected:
                                    modalSize == 'full' || modalSize == 'large',
                                isLarge: true,
                                previewColor: currentColor ?? AppColors.primary,
                                onTap: () {
                                  setModalState(() => modalSize = 'full');
                                  setState(() => _coverSize = 'full');
                                  if (currentColor != null) {
                                    AppDataController.instance.setTaskCover(
                                      widget.taskId,
                                      currentColor,
                                      size: 'full',
                                    );
                                  }
                                },
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 22),

                        // Bagian 2: Warna
                        Row(
                          children: [
                            Icon(
                              Icons.palette_outlined,
                              size: 18,
                              color: AppColors.textPrimary,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              'Warna',
                              style: AppTextStyles.sectionTitle.copyWith(
                                fontSize: 15,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        GridView.builder(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: _coverColors.length,
                          gridDelegate:
                              const SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: 5,
                                crossAxisSpacing: 10,
                                mainAxisSpacing: 10,
                                childAspectRatio: 1.45,
                              ),
                          itemBuilder: (context, index) {
                            final color = _coverColors[index];
                            final isSelected = modalColorVal == color.value;
                            return GestureDetector(
                              onTap: () {
                                setModalState(() {
                                  modalColorVal = color.value;
                                });
                                AppDataController.instance.setTaskCover(
                                  widget.taskId,
                                  color,
                                  size: modalSize,
                                );
                              },
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 160),
                                decoration: BoxDecoration(
                                  color: color,
                                  borderRadius: BorderRadius.circular(12),
                                  border: isSelected
                                      ? Border.all(
                                          color: AppColors.primary,
                                          width: 2.5,
                                        )
                                      : null,
                                ),
                                child: isSelected
                                    ? const Center(
                                        child: Icon(
                                          Icons.check_rounded,
                                          color: Colors.white,
                                          size: 20,
                                        ),
                                      )
                                    : null,
                              ),
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildSizePreviewOption({
    required bool isSelected,
    required bool isLarge,
    required Color previewColor,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        height: 92,
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isSelected ? AppColors.primary : AppColors.borderLight,
            width: isSelected ? 2 : 1.2,
          ),
        ),
        child: Stack(
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  height: isLarge ? 48 : 34,
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: previewColor.withOpacity(isSelected ? 0.65 : 0.35),
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                const Spacer(),
                Container(
                  height: 5,
                  width: 85,
                  decoration: BoxDecoration(
                    color: AppColors.borderLight,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
                const SizedBox(height: 5),
                Container(
                  height: 5,
                  width: 52,
                  decoration: BoxDecoration(
                    color: AppColors.borderLight,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ],
            ),
            if (isSelected)
              Positioned(
                top: 0,
                right: 0,
                child: Container(
                  padding: const EdgeInsets.all(2),
                  decoration: const BoxDecoration(
                    color: AppColors.primary,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.check_rounded,
                    size: 13,
                    color: Colors.white,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Color _getStatusColor(String status) {
    if (status == 'Done') return AppColors.success;
    if (status == 'In Progress') return AppColors.warning;
    return AppColors.textMuted;
  }

  Widget _buildAttachmentCard(Map<String, dynamic> att) {
    final String type = (att['type'] ?? 'link').toString();
    final String url = (att['url'] ?? '').toString();
    final String title = (att['name'] ?? 'Lampiran').toString();

    IconData iconData = Icons.link_rounded;
    if (type == 'image') iconData = Icons.image_outlined;
    if (type == 'file') iconData = Icons.insert_drive_file_outlined;

    return GestureDetector(
      onTap: () {
        if (url.isEmpty) return;

        if (type == 'image') {
          AttachmentViewer.showImage(context, url: url, fileName: title);
        } else if (type == 'file') {
          AttachmentViewer.showFile(context, url: url, fileName: title);
        } else {
          Clipboard.setData(ClipboardData(text: url));
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Tautan "$title" disalin ke clipboard')),
          );
        }
      },
      onLongPress: () {
        showDialog(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Hapus Lampiran?'),
            content: Text('Hapus "$title" dari tugas ini?'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Batal'),
              ),
              TextButton(
                onPressed: () {
                  Navigator.pop(ctx);
                  AppDataController.instance.removeTaskAttachment(
                    widget.taskId,
                    att['id'].toString(),
                  );
                },
                child: const Text('Hapus', style: TextStyle(color: Colors.red)),
              ),
            ],
          ),
        );
      },
      child: Column(
        children: [
          Container(
            width: 80,
            height: 80,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: AppRadius.roundedMd,
              border: Border.all(color: AppColors.borderLight),
            ),
            child: (type == 'image' && url.isNotEmpty)
                ? Image.network(
                    url,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) =>
                        Icon(iconData, color: AppColors.primary, size: 32),
                  )
                : Icon(iconData, color: AppColors.primary, size: 32),
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: 80,
            child: Text(
              title,
              textAlign: TextAlign.center,
              style: AppTextStyles.cardSubtitle.copyWith(fontSize: 10),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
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

  Widget _buildMemberAvatar(Color color, {required String initials}) {
    return Container(
      width: 32,
      height: 32,
      margin: const EdgeInsets.only(right: 8),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: color.withOpacity(0.15),
        border: Border.all(color: color.withOpacity(0.5)),
      ),
      child: Center(
        child: Text(
          initials,
          style: TextStyle(
            color: color,
            fontSize: 12,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
    );
  }

  void _showAssignMembersModal(
    Map<String, dynamic> task,
    List<dynamic> boardMembers,
  ) {
    final List currentTaskMembers = (task['members'] as List?) ?? [];
    final Set<String> selectedIds = currentTaskMembers
        .map((m) => (m is Map ? m['userId']?.toString() : '') ?? '')
        .where((id) => id.isNotEmpty)
        .toSet();

    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.surface,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setModalState) {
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
                      'Tugaskan Anggota',
                      style: AppTextStyles.screenTitle.copyWith(fontSize: 18),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Pilih anggota board yang bertanggung jawab pada tugas ini',
                      style: AppTextStyles.cardSubtitle.copyWith(fontSize: 12),
                    ),
                    const SizedBox(height: 16),
                    ConstrainedBox(
                      constraints: BoxConstraints(
                        maxHeight: MediaQuery.of(context).size.height * 0.45,
                      ),
                      child: ListView.builder(
                        shrinkWrap: true,
                        itemCount: boardMembers.length,
                        itemBuilder: (context, index) {
                          final m = boardMembers[index] as Map;
                          final String uid = m['userId']?.toString() ?? '';
                          final String name =
                              m['name']?.toString() ?? 'Anggota';
                          final String role = m['role']?.toString() ?? 'Member';
                          final int colorVal = m['color'] is int
                              ? m['color'] as int
                              : 0xFF00A896;
                          final bool isChecked = selectedIds.contains(uid);

                          return CheckboxListTile(
                            value: isChecked,
                            activeColor: AppColors.primary,
                            contentPadding: EdgeInsets.zero,
                            secondary: CircleAvatar(
                              radius: 18,
                              backgroundColor: Color(colorVal)
                                  .withOpacity(0.15),
                              child: Text(
                                _getInitials(name),
                                style: TextStyle(
                                  color: Color(colorVal),
                                  fontWeight: FontWeight.bold,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                            title: Text(
                              name,
                              style: AppTextStyles.cardTitle.copyWith(
                                fontSize: 14,
                              ),
                            ),
                            subtitle: Text(
                              role,
                              style: AppTextStyles.cardSubtitle.copyWith(
                                fontSize: 11,
                              ),
                            ),
                            onChanged: (val) {
                              setModalState(() {
                                if (val == true) {
                                  selectedIds.add(uid);
                                } else {
                                  selectedIds.remove(uid);
                                }
                              });
                            },
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 16),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: () async {
                          final chosenMembers = boardMembers
                              .where(
                                (m) =>
                                    m is Map &&
                                    selectedIds.contains(
                                      m['userId']?.toString(),
                                    ),
                              )
                              .map((m) => Map<String, dynamic>.from(m as Map))
                              .toList();

                          final messenger = ScaffoldMessenger.of(this.context);
                          Navigator.pop(ctx);
                          final bool success = await AppDataController.instance
                              .updateTaskAssignees(
                                taskId: widget.taskId,
                                selectedMembers: chosenMembers,
                              );

                          if (mounted) {
                            messenger.showSnackBar(
                              SnackBar(
                                content: Text(
                                  success
                                      ? 'Penugasan anggota berhasil diperbarui'
                                      : 'Gagal memperbarui penugasan anggota. Periksa koneksi dan izin Anda, lalu coba lagi.',
                                ),
                                backgroundColor: success
                                    ? AppColors.primary
                                    : AppColors.error,
                              ),
                            );
                          }
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: const Text(
                          'Simpan Penugasan',
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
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
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: AppDataController.instance,
      builder: (context, _) {
        final task = AppDataController.instance.tasks.firstWhere(
          (t) => t['id'] == widget.taskId,
          orElse: () => <String, dynamic>{'title': 'Tugas tidak ditemukan'},
        );

        if (task['id'] == null) {
          return const Scaffold(
            body: Center(child: Text('Tugas tidak ditemukan')),
          );
        }

        final subtasks = (task['subtasks'] as List?) ?? [];
        final comments = (task['comments'] as List?) ?? [];
        final attachments = (task['attachments'] as List?) ?? [];
        final currentUser = AppDataController.instance.currentUserProfile;

        final completedSubtasks = subtasks
            .where((s) => s['isDone'] == true)
            .length;
        final board = AppDataController.instance.boards.firstWhere(
          (b) => b['id'] == task['boardId'],
          orElse: () => <String, dynamic>{'title': 'Unknown'},
        );
        final boardMembers = (board['members'] as List?) ?? [];
        final String currentStatus = task['status'] ?? 'To Do';

        final int? coverColorVal = task['coverColor'] != null
            ? int.tryParse(task['coverColor'].toString())
            : null;
        final Color? coverColor = coverColorVal != null
            ? Color(coverColorVal)
            : null;
        final String activeCoverSize =
            task['coverSize']?.toString() ?? _coverSize;
        final bool isFullCover =
            activeCoverSize == 'full' || activeCoverSize == 'large';

        // Warna teks & ikon adaptif khusus di dalam persegi kartu Cover
        final bool isDarkCover =
            coverColor != null &&
            ThemeData.estimateBrightnessForColor(coverColor) == Brightness.dark;
        final Color coverTextColor = coverColor == null
            ? AppColors.textPrimary
            : (isDarkCover ? Colors.white : const Color(0xFF1E293B));
        final Color coverIconBoxBg = coverColor == null
            ? const Color(0xFFD1F2EB)
            : (isDarkCover
                  ? Colors.white.withOpacity(0.22)
                  : Colors.black.withOpacity(0.08));
        final Color coverIconColor = coverColor == null
            ? AppColors.primary
            : coverTextColor;

        final String startDateDisplay =
            (task['startDate'] != null && task['startDate'] != 'Tanggal')
            ? "${task['startDate']} ${task['startTime'] ?? ''}".trim()
            : "";
        final String dueDateDisplay =
            (task['dueDate'] != null && task['dueDate'] != 'Tanggal')
            ? "${task['dueDate']} ${task['dueTime'] ?? ''}".trim()
            : "";

        // Cek peran user per-board, status review, dan status overdue
        final bool isManager = AppDataController.instance.canManageBoard(
          task['boardId']?.toString() ?? '',
        );

        final String reviewStatus = task['reviewStatus']?.toString() ?? 'none';
        final String? reviewNote = task['reviewNote']?.toString();
        final bool showReviewSection =
            reviewStatus != 'none' || (isManager && task['isDone'] == true);

        final bool isOverdue = AppDataController.instance.isTaskOverdue(task);
        final bool isLockedForMember = isOverdue && !isManager;
        final bool canEditTask = AppDataController.instance.canUserEditTask(
          widget.taskId,
        );
        final bool isEditBlocked = isLockedForMember || !canEditTask;

        void showEditBlocked() {
          if (isLockedForMember) {
            _showLockedSnackBar();
          } else {
            _showEditPermissionSnackBar();
          }
        }

        final double bottomInset = MediaQuery.of(context).viewInsets.bottom;
        final bool isEditingSubtask = _subtaskFocusNode.hasFocus;
        final double systemNavPadding = MediaQuery.of(context)
            .viewPadding
            .bottom;

        final Color myAvatarColor = currentUser['avatarColor'] is int
            ? Color(currentUser['avatarColor'] as int)
            : AppColors.primary;
        final String myInitials =
            (currentUser['initials'] ??
                    _getInitials(currentUser['name']?.toString() ?? 'U'))
                .toString();
        final bool canDeleteTask = AppDataController.instance.canUserDeleteTask(
          widget.taskId,
        );

        return Scaffold(
          backgroundColor: AppColors.background,
          extendBodyBehindAppBar: true,
          resizeToAvoidBottomInset: true,
          appBar: AppBar(
            backgroundColor: Colors.transparent,
            elevation: 0,
            scrolledUnderElevation: 0,
            iconTheme: IconThemeData(color: AppColors.textPrimary),
            title: Text(
              'Detail Task',
              style: AppTextStyles.screenTitle.copyWith(
                fontSize: 18,
                color: AppColors.textPrimary,
              ),
            ),
            centerTitle: true,
            actions: [
              if (canDeleteTask)
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: _isDeletingTask
                      ? const Center(
                          child: SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: AppColors.error,
                            ),
                          ),
                        )
                      : IconButton(
                          tooltip: 'Hapus Task',
                          icon: const Icon(
                            Icons.delete_outline_rounded,
                            color: AppColors.error,
                          ),
                          onPressed: () => _confirmDeleteTask(task),
                        ),
                ),
            ],
          ),
          body: Stack(
            children: [
              // Aksen dekoratif mint halus di pojok kanan atas
              Positioned(
                top: -35,
                right: -35,
                child: IgnorePointer(
                  child: Container(
                    width: 150,
                    height: 150,
                    decoration: BoxDecoration(
                      color: AppColors.primary.withOpacity(0.08),
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
              ),
              SafeArea(
                bottom: false,
                child: Column(
                  children: [
                    Expanded(
                      child: SingleChildScrollView(
                        controller: _scrollController,
                        padding: EdgeInsets.only(
                          left: AppSpacing.screenPadding.left,
                          right: AppSpacing.screenPadding.right,
                          top: 8,
                          bottom: 24,
                        ),
                        physics: const BouncingScrollPhysics(),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // 1. KARTU COVER (Persegi ini yang berubah warna saat dipilih)
                            GestureDetector(
                              onTap: isEditBlocked
                                  ? null
                                  : () => _showCoverSettingsModal(task),
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 220),
                                curve: Curves.easeOutCubic,
                                width: double.infinity,
                                constraints: BoxConstraints(
                                  minHeight: (coverColor != null && isFullCover)
                                      ? 124
                                      : 68,
                                ),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 12,
                                ),
                                decoration: BoxDecoration(
                                  color: coverColor ?? AppColors.surface,
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(
                                    color: coverColor != null
                                        ? coverColor.withOpacity(0.85)
                                        : AppColors.borderLight,
                                    width: 1.2,
                                  ),
                                  boxShadow: [AppShadows.card],
                                ),
                                child: Align(
                                  alignment: (coverColor != null && isFullCover)
                                      ? Alignment.bottomLeft
                                      : Alignment.centerLeft,
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Container(
                                        width: 44,
                                        height: 44,
                                        decoration: BoxDecoration(
                                          color: coverIconBoxBg,
                                          borderRadius: BorderRadius.circular(
                                            12,
                                          ),
                                        ),
                                        child: Icon(
                                          Icons.image_outlined,
                                          size: 22,
                                          color: coverIconColor,
                                        ),
                                      ),
                                      const SizedBox(width: 14),
                                      Text(
                                        'Cover',
                                        style: AppTextStyles.cardTitle.copyWith(
                                          fontSize: 15,
                                          fontWeight: FontWeight.w600,
                                          color: coverTextColor,
                                        ),
                                      ),
                                      if (!isEditBlocked) ...[
                                        const SizedBox(width: 6),
                                        Icon(
                                          Icons.edit_outlined,
                                          size: 15,
                                          color: coverTextColor.withOpacity(
                                            0.75,
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 14),

                            // 2. KARTU JUDUL TASK & STATUS
                            Container(
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                color: AppColors.surface,
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color: AppColors.borderLight,
                                  width: 1.2,
                                ),
                                boxShadow: [AppShadows.card],
                              ),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.center,
                                children: [
                                  GestureDetector(
                                    onTap: () {
                                      if (isEditBlocked) {
                                        showEditBlocked();
                                        return;
                                      }
                                      AppDataController.instance
                                          .toggleTaskCompletion(widget.taskId);
                                    },
                                    child: Container(
                                      width: 44,
                                      height: 44,
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        color: task['isDone'] == true
                                            ? AppColors.primary
                                            : Colors.transparent,
                                        border: Border.all(
                                          color: task['isDone'] == true
                                              ? AppColors.primary
                                              : AppColors.border,
                                          width: 2,
                                        ),
                                      ),
                                      child: task['isDone'] == true
                                          ? const Icon(
                                              Icons.check_rounded,
                                              color: Colors.white,
                                              size: 24,
                                            )
                                          : null,
                                    ),
                                  ),
                                  const SizedBox(width: 14),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          task['title'] ?? '',
                                          style: AppTextStyles.screenTitle
                                              .copyWith(
                                                fontSize: 17,
                                                decoration:
                                                    (task['isDone'] == true)
                                                    ? TextDecoration.lineThrough
                                                    : null,
                                              ),
                                        ),
                                        const SizedBox(height: 5),
                                        Row(
                                          children: [
                                            Icon(
                                              Icons.folder_rounded,
                                              size: 14,
                                              color: AppColors.textMuted,
                                            ),
                                            const SizedBox(width: 5),
                                            Expanded(
                                              child: Text(
                                                '${board['title']} • ${task['listName'] ?? 'No List'}',
                                                style: AppTextStyles
                                                    .cardSubtitle
                                                    .copyWith(fontSize: 12),
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  AnimatedContainer(
                                    duration: const Duration(milliseconds: 300),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 6,
                                    ),
                                    decoration: BoxDecoration(
                                      color: _getStatusColor(currentStatus)
                                          .withOpacity(0.15),
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Text(
                                      currentStatus,
                                      style: AppTextStyles.cardSubtitle
                                          .copyWith(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                            color: _getStatusColor(
                                              currentStatus,
                                            ),
                                          ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 16),

                            // 3. BANNER PENGUNCIAN JIKA OVERDUE
                            if (isOverdue) ...[
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  color: AppColors.priorityHighBg,
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(
                                    color: AppColors.error.withOpacity(0.45),
                                    width: 1.2,
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    const Icon(
                                      Icons.lock_clock_rounded,
                                      color: AppColors.error,
                                      size: 22,
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            isLockedForMember
                                                ? 'Akses Dikunci (Melewati Tenggat)'
                                                : 'Tugas Melewati Tenggat Waktu',
                                            style: AppTextStyles.cardTitle
                                                .copyWith(
                                                  fontSize: 13,
                                                  color: AppColors
                                                      .priorityHighText,
                                                ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            isLockedForMember
                                                ? 'Batas waktu pengerjaan telah berakhir. Hubungi Manager untuk memperpanjang Due Date.'
                                                : 'Tugas ini telah melewati tenggat. Sebagai Manager, Anda dapat memperpanjang Due Date di bawah untuk membuka kunci bagi anggota.',
                                            style: AppTextStyles.cardSubtitle
                                                .copyWith(
                                                  fontSize: 11,
                                                  color: AppColors
                                                      .priorityHighText
                                                      .withOpacity(0.9),
                                                  height: 1.35,
                                                ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 16),
                            ],

                            // 4. PANEL VALIDASI & REVISI MANAGER
                            if (showReviewSection) ...[
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  color: reviewStatus == 'approved'
                                      ? AppColors.priorityLowBg
                                      : reviewStatus == 'revision'
                                      ? AppColors.priorityHighBg
                                      : AppColors.primarySurface,
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(
                                    color: reviewStatus == 'approved'
                                        ? AppColors.success.withOpacity(0.4)
                                        : reviewStatus == 'revision'
                                        ? AppColors.error.withOpacity(0.4)
                                        : AppColors.primary.withOpacity(0.35),
                                  ),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Icon(
                                          reviewStatus == 'approved'
                                              ? Icons.verified_rounded
                                              : reviewStatus == 'revision'
                                              ? Icons.assignment_return_rounded
                                              : Icons.hourglass_empty_rounded,
                                          size: 19,
                                          color: reviewStatus == 'approved'
                                              ? AppColors.success
                                              : reviewStatus == 'revision'
                                              ? AppColors.error
                                              : AppColors.primary,
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Text(
                                            reviewStatus == 'approved'
                                                ? 'Tugas Tervalidasi (Valid)'
                                                : reviewStatus == 'revision'
                                                ? 'Perlu Revisi dari Manager'
                                                : 'Menunggu Validasi Manager',
                                            style: AppTextStyles.cardTitle
                                                .copyWith(
                                                  fontSize: 13.5,
                                                  color:
                                                      reviewStatus == 'approved'
                                                      ? AppColors
                                                            .priorityLowText
                                                      : reviewStatus ==
                                                            'revision'
                                                      ? AppColors
                                                            .priorityHighText
                                                      : AppColors.primary,
                                                ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    if (reviewNote != null &&
                                        reviewNote.isNotEmpty) ...[
                                      const SizedBox(height: 8),
                                      Container(
                                        width: double.infinity,
                                        padding: const EdgeInsets.all(10),
                                        decoration: BoxDecoration(
                                          color: AppColors.surface,
                                          borderRadius: BorderRadius.circular(
                                            10,
                                          ),
                                        ),
                                        child: Text(
                                          'Catatan Manager: "$reviewNote"',
                                          style: AppTextStyles.cardSubtitle
                                              .copyWith(
                                                fontSize: 12,
                                                color: AppColors.textPrimary,
                                              ),
                                        ),
                                      ),
                                    ],
                                    if (isManager &&
                                        (reviewStatus == 'pending_review' ||
                                            (task['isDone'] == true &&
                                                reviewStatus !=
                                                    'approved'))) ...[
                                      const SizedBox(height: 12),
                                      Row(
                                        children: [
                                          Expanded(
                                            child: OutlinedButton.icon(
                                              onPressed: _showRevisionDialog,
                                              icon: const Icon(
                                                Icons.edit_note_rounded,
                                                size: 18,
                                              ),
                                              label: const Text(
                                                'Revisi',
                                                style: TextStyle(
                                                  fontSize: 12.5,
                                                  fontWeight: FontWeight.w600,
                                                ),
                                              ),
                                              style: OutlinedButton.styleFrom(
                                                backgroundColor:
                                                    AppColors.surface,
                                                foregroundColor: const Color(
                                                  0xFFE05252,
                                                ),
                                                side: const BorderSide(
                                                  color: Color(0xFFF2B8B5),
                                                ),
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                      vertical: 12,
                                                    ),
                                                shape: RoundedRectangleBorder(
                                                  borderRadius:
                                                      BorderRadius.circular(12),
                                                ),
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 10),
                                          Expanded(
                                            child: ElevatedButton.icon(
                                              onPressed: () async {
                                                await AppDataController.instance
                                                    .reviewTaskDecision(
                                                      taskId: widget.taskId,
                                                      isApproved: true,
                                                    );
                                                if (mounted) {
                                                  ScaffoldMessenger.of(context)
                                                      .showSnackBar(
                                                        const SnackBar(
                                                          content: Text(
                                                            'Tugas disetujui sebagai Valid',
                                                          ),
                                                          backgroundColor:
                                                              AppColors.success,
                                                        ),
                                                      );
                                                }
                                              },
                                              icon: const Icon(
                                                Icons
                                                    .check_circle_outline_rounded,
                                                size: 18,
                                                color: Colors.white,
                                              ),
                                              label: const Text(
                                                'Setujui (Valid)',
                                                style: TextStyle(
                                                  fontSize: 12.5,
                                                  fontWeight: FontWeight.w600,
                                                  color: Colors.white,
                                                ),
                                              ),
                                              style: ElevatedButton.styleFrom(
                                                backgroundColor:
                                                    AppColors.primary,
                                                elevation: 0,
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                      vertical: 12,
                                                    ),
                                                shape: RoundedRectangleBorder(
                                                  borderRadius:
                                                      BorderRadius.circular(12),
                                                ),
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                    if (!isManager &&
                                        reviewStatus == 'revision') ...[
                                      const SizedBox(height: 10),
                                      SizedBox(
                                        width: double.infinity,
                                        child: ElevatedButton.icon(
                                          onPressed: isEditBlocked
                                              ? showEditBlocked
                                              : () async {
                                                  await AppDataController
                                                      .instance
                                                      .submitTaskForReview(
                                                        widget.taskId,
                                                      );
                                                  if (mounted) {
                                                    ScaffoldMessenger.of(
                                                      context,
                                                    ).showSnackBar(
                                                      const SnackBar(
                                                        content: Text(
                                                          'Revisi dikirim ulang untuk validasi Manager',
                                                        ),
                                                        backgroundColor:
                                                            AppColors.primary,
                                                      ),
                                                    );
                                                  }
                                                },
                                          icon: const Icon(
                                            Icons.send_rounded,
                                            size: 16,
                                            color: Colors.white,
                                          ),
                                          label: const Text(
                                            'Kirim Ulang Hasil Revisi',
                                            style: TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.bold,
                                              color: Colors.white,
                                            ),
                                          ),
                                          style: ElevatedButton.styleFrom(
                                            backgroundColor: AppColors.primary,
                                            elevation: 0,
                                            shape: RoundedRectangleBorder(
                                              borderRadius:
                                                  BorderRadius.circular(12),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                              const SizedBox(height: 18),
                            ],

                            // 5. DESKRIPSI
                            Row(
                              children: [
                                Icon(
                                  Icons.description_outlined,
                                  size: 20,
                                  color: AppColors.textPrimary,
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  'Deskripsi',
                                  style: AppTextStyles.sectionTitle,
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            TextField(
                              controller: _descCtrl,
                              focusNode: _descFocusNode,
                              readOnly: isEditBlocked,
                              maxLines: 4,
                              style: AppTextStyles.inputText.copyWith(
                                fontSize: 13.5,
                                height: 1.5,
                                color: AppColors.textSecondary,
                              ),
                              decoration: InputDecoration(
                                hintText: 'Tulis deskripsi...',
                                hintStyle: AppTextStyles.cardSubtitle,
                                enabledBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(14),
                                  borderSide: BorderSide(
                                    color: AppColors.borderLight,
                                  ),
                                ),
                                focusedBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(14),
                                  borderSide: const BorderSide(
                                    color: AppColors.primary,
                                    width: 1.4,
                                  ),
                                ),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(14),
                                  borderSide: BorderSide(
                                    color: AppColors.borderLight,
                                  ),
                                ),
                                filled: true,
                                fillColor: AppColors.surface,
                              ),
                            ),

                            if (_isEditingDesc && !isEditBlocked) ...[
                              const SizedBox(height: 8),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.end,
                                children: [
                                  InkWell(
                                    onTap: _saveDescription,
                                    borderRadius: BorderRadius.circular(20),
                                    child: Container(
                                      padding: const EdgeInsets.all(8),
                                      decoration: BoxDecoration(
                                        color: Colors.green.shade50,
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                          color: Colors.green,
                                          width: 1.5,
                                        ),
                                      ),
                                      child: const Icon(
                                        Icons.check,
                                        color: Colors.green,
                                        size: 20,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  InkWell(
                                    onTap: _cancelDescriptionEdit,
                                    borderRadius: BorderRadius.circular(20),
                                    child: Container(
                                      padding: const EdgeInsets.all(8),
                                      decoration: BoxDecoration(
                                        color: Colors.red.shade50,
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                          color: Colors.red,
                                          width: 1.5,
                                        ),
                                      ),
                                      child: const Icon(
                                        Icons.close,
                                        color: Colors.red,
                                        size: 20,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                            const SizedBox(height: 18),

                            // 6. START DATE & DUE DATE (PIL INTERAKTIF)
                            Row(
                              children: [
                                Icon(
                                  Icons.access_time_rounded,
                                  color: AppColors.textPrimary,
                                  size: 19,
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  'Start date',
                                  style: AppTextStyles.sectionTitle.copyWith(
                                    fontSize: 15,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            InkWell(
                              onTap: () {
                                if (isEditBlocked) {
                                  showEditBlocked();
                                  return;
                                }
                                _showStartDateDialog(task);
                              },
                              borderRadius: BorderRadius.circular(12),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 13,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.surfaceMuted,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Row(
                                  children: [
                                    const Icon(
                                      Icons.calendar_today_outlined,
                                      size: 18,
                                      color: AppColors.primary,
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Text(
                                        startDateDisplay.isNotEmpty
                                            ? startDateDisplay
                                            : 'Pilih tanggal mulai',
                                        style: AppTextStyles.cardTitle.copyWith(
                                          fontSize: 14,
                                          color: startDateDisplay.isNotEmpty
                                              ? AppColors.textPrimary
                                              : AppColors.textMuted,
                                        ),
                                      ),
                                    ),
                                    Icon(
                                      Icons.chevron_right_rounded,
                                      size: 20,
                                      color: AppColors.textMuted,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(height: 16),

                            Row(
                              children: [
                                Icon(
                                  Icons.access_time_rounded,
                                  color: AppColors.textPrimary,
                                  size: 19,
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  'Due date',
                                  style: AppTextStyles.sectionTitle.copyWith(
                                    fontSize: 15,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            InkWell(
                              onTap: () {
                                if (isEditBlocked) {
                                  showEditBlocked();
                                  return;
                                }
                                _showDueDateDialog(task);
                              },
                              borderRadius: BorderRadius.circular(12),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 13,
                                ),
                                decoration: BoxDecoration(
                                  color: isOverdue
                                      ? AppColors.priorityHighBg
                                      : AppColors.surfaceMuted,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      Icons.calendar_today_outlined,
                                      size: 18,
                                      color: isOverdue
                                          ? AppColors.error
                                          : AppColors.primary,
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Text(
                                        dueDateDisplay.isNotEmpty
                                            ? dueDateDisplay
                                            : 'Pilih tenggat waktu',
                                        style: AppTextStyles.cardTitle.copyWith(
                                          fontSize: 14,
                                          color: isOverdue
                                              ? AppColors.error
                                              : (dueDateDisplay.isNotEmpty
                                                    ? AppColors.textPrimary
                                                    : AppColors.textMuted),
                                          fontWeight: isOverdue
                                              ? FontWeight.bold
                                              : FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                    Icon(
                                      Icons.chevron_right_rounded,
                                      size: 20,
                                      color: AppColors.textMuted,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(height: 22),

                            // 7. LAMPIRAN
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Row(
                                  children: [
                                    Icon(
                                      Icons.attach_file_rounded,
                                      size: 20,
                                      color: AppColors.textPrimary,
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      'Lampiran',
                                      style: AppTextStyles.sectionTitle,
                                    ),
                                  ],
                                ),
                                IconButton(
                                  icon: const Icon(Icons.add_rounded, size: 22),
                                  color: AppColors.primary,
                                  onPressed: () {
                                    if (isEditBlocked) {
                                      showEditBlocked();
                                      return;
                                    }
                                    _showAttachmentBottomSheet();
                                  },
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            UploadProgressCard(
                              status: _uploadStatus,
                              progress: _uploadProgress,
                              fileName: _uploadingFileName,
                              errorMessage: _uploadErrorMsg,
                            ),
                            if (attachments.isEmpty)
                              Text(
                                'Belum ada lampiran.',
                                style: AppTextStyles.cardSubtitle,
                              )
                            else
                              SingleChildScrollView(
                                scrollDirection: Axis.horizontal,
                                physics: const BouncingScrollPhysics(),
                                child: Row(
                                  children: attachments.map((att) {
                                    return Padding(
                                      padding: const EdgeInsets.only(right: 12),
                                      child: _buildAttachmentCard(
                                        Map<String, dynamic>.from(att as Map),
                                      ),
                                    );
                                  }).toList(),
                                ),
                              ),
                            const SizedBox(height: 22),

                            // 8. SUBTASK
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Row(
                                  children: [
                                    Icon(
                                      Icons.checklist_rounded,
                                      size: 20,
                                      color: AppColors.textPrimary,
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      'Subtask',
                                      style: AppTextStyles.sectionTitle,
                                    ),
                                  ],
                                ),
                                Text(
                                  '$completedSubtasks/${subtasks.length} selesai',
                                  style: AppTextStyles.cardSubtitle,
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            ...List.generate(subtasks.length, (index) {
                              final item = subtasks[index];
                              final isDone = item['isDone'] == true;
                              return Padding(
                                padding: const EdgeInsets.only(bottom: 8),
                                child: Row(
                                  children: [
                                    GestureDetector(
                                      onTap: isEditBlocked
                                          ? showEditBlocked
                                          : () => AppDataController.instance
                                                .toggleSubtask(
                                                  widget.taskId,
                                                  index,
                                                ),
                                      child: Container(
                                        width: 22,
                                        height: 22,
                                        decoration: BoxDecoration(
                                          color: isDone
                                              ? AppColors.primary
                                              : Colors.transparent,
                                          borderRadius: BorderRadius.circular(
                                            6,
                                          ),
                                          border: Border.all(
                                            color: isDone
                                                ? AppColors.primary
                                                : AppColors.border,
                                            width: 1.6,
                                          ),
                                        ),
                                        child: isDone
                                            ? const Icon(
                                                Icons.check_rounded,
                                                size: 15,
                                                color: Colors.white,
                                              )
                                            : null,
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Text(
                                        item['title'] ?? '',
                                        style: AppTextStyles.cardTitle.copyWith(
                                          fontSize: 14,
                                          fontWeight: FontWeight.normal,
                                          decoration: isDone
                                              ? TextDecoration.lineThrough
                                              : null,
                                          color: isDone
                                              ? AppColors.textMuted
                                              : AppColors.textPrimary,
                                        ),
                                      ),
                                    ),
                                    IconButton(
                                      icon: const Icon(
                                        Icons.close_rounded,
                                        size: 18,
                                      ),
                                      color: AppColors.textMuted,
                                      onPressed: isEditBlocked
                                          ? showEditBlocked
                                          : () {
                                              AppDataController.instance
                                                  .deleteSubtask(
                                                    widget.taskId,
                                                    index,
                                                  );
                                            },
                                    ),
                                  ],
                                ),
                              );
                            }),
                            Row(
                              children: [
                                InkWell(
                                  onTap: isEditBlocked
                                      ? showEditBlocked
                                      : _addSubtask,
                                  borderRadius: BorderRadius.circular(12),
                                  child: const Padding(
                                    padding: EdgeInsets.all(4.0),
                                    child: Icon(
                                      Icons.add_rounded,
                                      size: 22,
                                      color: AppColors.primary,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: TextField(
                                    controller: _subtaskCtrl,
                                    focusNode: _subtaskFocusNode,
                                    enabled: !isEditBlocked,
                                    decoration: InputDecoration(
                                      hintText: isLockedForMember
                                          ? 'Subtask terkunci (melewati deadline)'
                                          : !canEditTask
                                          ? 'Anda tidak memiliki izin mengedit task'
                                          : 'Tambah subtask...',
                                      hintStyle: AppTextStyles.cardSubtitle
                                          .copyWith(fontSize: 13.5),
                                      filled: true,
                                      fillColor: AppColors.surfaceMuted,
                                      contentPadding:
                                          const EdgeInsets.symmetric(
                                            horizontal: 14,
                                            vertical: 12,
                                          ),
                                      border: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(14),
                                        borderSide: BorderSide.none,
                                      ),
                                      isDense: true,
                                    ),
                                    style: AppTextStyles.inputText.copyWith(
                                      fontSize: 14,
                                    ),
                                    onSubmitted: (_) => _addSubtask(),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 22),

                            // 9. ANGGOTA DITUGASKAN
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Row(
                                  children: [
                                    Icon(
                                      Icons.person_outline_rounded,
                                      size: 20,
                                      color: AppColors.textPrimary,
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      'Anggota Ditugaskan',
                                      style: AppTextStyles.sectionTitle,
                                    ),
                                  ],
                                ),
                                if (isManager)
                                  TextButton.icon(
                                    onPressed: () => _showAssignMembersModal(
                                      task,
                                      boardMembers,
                                    ),
                                    icon: const Icon(
                                      Icons.person_add_alt_1_rounded,
                                      size: 16,
                                      color: AppColors.primary,
                                    ),
                                    label: const Text(
                                      'Atur',
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.bold,
                                        color: AppColors.primary,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            if ((task['members'] as List? ?? []).isEmpty)
                              Text(
                                isManager
                                    ? 'Belum ada anggota ditugaskan. Ketuk "Atur" untuk memilih anggota.'
                                    : 'Belum ada anggota ditugaskan pada tugas ini.',
                                style: AppTextStyles.cardSubtitle,
                              )
                            else
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: (task['members'] as List).map((m) {
                                  final name =
                                      m['name']?.toString() ?? 'Anggota';
                                  final colorVal = m['color'] is int
                                      ? m['color'] as int
                                      : 0xFF00A896;
                                  return Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 6,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppColors.primarySurface,
                                      borderRadius: BorderRadius.circular(20),
                                      border: Border.all(
                                        color: AppColors.primary.withOpacity(
                                          0.35,
                                        ),
                                      ),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        CircleAvatar(
                                          radius: 12,
                                          backgroundColor: Color(colorVal),
                                          child: Text(
                                            _getInitials(name),
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 9.5,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Text(
                                          name,
                                          style: const TextStyle(
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w600,
                                            color: AppColors.primary,
                                          ),
                                        ),
                                      ],
                                    ),
                                  );
                                }).toList(),
                              ),
                            const SizedBox(height: 22),

                            // 10. DAFTAR KOMENTAR
                            Row(
                              children: [
                                Icon(
                                  Icons.chat_bubble_outline_rounded,
                                  size: 20,
                                  color: AppColors.textPrimary,
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  'Komentar',
                                  style: AppTextStyles.sectionTitle,
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            if (comments.isEmpty)
                              Text(
                                'Belum ada komentar.',
                                style: AppTextStyles.cardSubtitle,
                              )
                            else
                              ...comments.map((comment) {
                                final authorName =
                                    comment['author']?.toString() ?? 'Unknown';
                                return Container(
                                  margin: const EdgeInsets.only(bottom: 10),
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: AppColors.surface,
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(
                                      color: AppColors.borderLight,
                                    ),
                                  ),
                                  child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      CircleAvatar(
                                        radius: 16,
                                        backgroundColor: AppColors.primary,
                                        child: Text(
                                          _getInitials(authorName),
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 10.5,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Row(
                                              mainAxisAlignment:
                                                  MainAxisAlignment
                                                      .spaceBetween,
                                              children: [
                                                Text(
                                                  authorName,
                                                  style: AppTextStyles.cardTitle
                                                      .copyWith(fontSize: 13),
                                                ),
                                                Text(
                                                  comment['time'] ?? '',
                                                  style: AppTextStyles
                                                      .cardSubtitle
                                                      .copyWith(fontSize: 10.5),
                                                ),
                                              ],
                                            ),
                                            const SizedBox(height: 4),
                                            Text(
                                              comment['text'] ?? '',
                                              style: AppTextStyles.inputText
                                                  .copyWith(fontSize: 13),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                              }),
                            const SizedBox(height: 12),
                          ],
                        ),
                      ),
                    ),

                    // 11. INPUT KOMENTAR BAWAH (AMAN DARI BAR NAVIGASI HP)
                    // Disembunyikan saat pengguna mengisi subtask supaya
                    // keyboard tidak mendorong composer naik menutupi kolom
                    // subtask.
                    if (!isEditingSubtask)
                      SafeArea(
                        top: false,
                        child: Padding(
                          padding: EdgeInsets.fromLTRB(
                            16,
                            6,
                            16,
                            bottomInset > 0
                                ? 8
                                : (systemNavPadding > 0 ? 8 : 14),
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (_commentMentionQuery != null)
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 8),
                                  child: MentionSuggestionBox(
                                    members: boardMembers,
                                    query: _commentMentionQuery!,
                                    currentUserId:
                                        currentUser['id']?.toString() ?? '',
                                    onSelectMember: (name) {
                                      MentionHelper.insertMention(
                                        _commentCtrl,
                                        name,
                                      );
                                      setState(
                                        () => _commentMentionQuery = null,
                                      );
                                    },
                                  ),
                                ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 8,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.surface,
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(
                                    color: AppColors.borderLight,
                                  ),
                                  boxShadow: [AppShadows.card],
                                ),
                                child: Row(
                                  children: [
                                    CircleAvatar(
                                      radius: 16,
                                      backgroundColor: myAvatarColor,
                                      child: Text(
                                        myInitials,
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: TextField(
                                        controller: _commentCtrl,
                                        style: AppTextStyles.inputText.copyWith(
                                          fontSize: 13.5,
                                        ),
                                        decoration: InputDecoration(
                                          hintText: 'Tulis komentar...',
                                          hintStyle: AppTextStyles.cardSubtitle
                                              .copyWith(fontSize: 13),
                                          isDense: true,
                                          contentPadding:
                                              const EdgeInsets.symmetric(
                                                horizontal: 14,
                                                vertical: 10,
                                              ),
                                          filled: true,
                                          fillColor: AppColors.surfaceMuted,
                                          border: OutlineInputBorder(
                                            borderRadius: BorderRadius.circular(
                                              14,
                                            ),
                                            borderSide: BorderSide.none,
                                          ),
                                        ),
                                        onSubmitted: (_) => _addComment(),
                                      ),
                                    ),
                                    const SizedBox(width: 4),
                                    IconButton(
                                      icon: const Icon(
                                        Icons.send_rounded,
                                        size: 20,
                                      ),
                                      color: AppColors.primary,
                                      onPressed: _addComment,
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
