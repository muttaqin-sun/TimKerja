import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';

import '../../../../data/app_data.dart';
import '../../../../theme/app_theme.dart';

class ReportsTab extends StatefulWidget {
  final String boardId;
  final bool isManager;

  const ReportsTab({super.key, required this.boardId, required this.isManager});

  @override
  State<ReportsTab> createState() => _ReportsTabState();
}

class _ReportsTabState extends State<ReportsTab> {
  String _selectedPeriod = 'Semua Waktu';
  bool _showAllMembers = false;
  bool _showAllActivities = false;
  bool _isExporting = false;

  bool _isTaskCompleted(Map<String, dynamic> task) {
    if (task['isDone'] == true) return true;
    final status = (task['status']?.toString() ?? '').toLowerCase();
    final listName = (task['listName']?.toString() ?? '').toLowerCase();
    return status == 'done' ||
        listName.contains('selesai') ||
        listName.contains('done');
  }

  bool _isTaskInProgress(Map<String, dynamic> task) {
    if (_isTaskCompleted(task)) return false;
    final status = (task['status']?.toString() ?? '').toLowerCase();
    final listName = (task['listName']?.toString() ?? '').toLowerCase();
    return status == 'in progress' ||
        listName.contains('proses') ||
        listName.contains('dikerjakan') ||
        listName.contains('review');
  }

  String _getInitials(String name) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return '-';
    final parts = trimmed.split(RegExp(r'\s+'));
    if (parts.length > 1) {
      return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    }
    return trimmed.substring(0, trimmed.length >= 2 ? 2 : 1).toUpperCase();
  }

  void _selectPeriod() {
    const periods = ['Semua Waktu', 'Minggu Ini', 'Bulan Ini'];
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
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
                'Pilih Periode Laporan',
                style: AppTextStyles.cardTitle.copyWith(fontSize: 16),
              ),
              const SizedBox(height: 8),
              ...periods.map((p) {
                final selected = p == _selectedPeriod;
                return ListTile(
                  leading: Icon(
                    selected
                        ? Icons.radio_button_checked_rounded
                        : Icons.radio_button_unchecked_rounded,
                    color: selected ? AppColors.primary : AppColors.textMuted,
                  ),
                  title: Text(
                    p,
                    style: AppTextStyles.inputText.copyWith(
                      color: selected
                          ? AppColors.primary
                          : AppColors.textPrimary,
                      fontWeight: selected
                          ? FontWeight.bold
                          : FontWeight.normal,
                    ),
                  ),
                  onTap: () {
                    setState(() => _selectedPeriod = p);
                    Navigator.pop(ctx);
                  },
                );
              }),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _exportPdfReport({
    required String boardTitle,
    required int totalTasks,
    required int completedCount,
    required int inProgressCount,
    required int notStartedCount,
    required int percentInt,
    required List memberStats,
    required List tasks,
  }) async {
    setState(() => _isExporting = true);
    try {
      final now = DateTime.now();
      final dateStr =
          '${now.day.toString().padLeft(2, '0')}/${now.month.toString().padLeft(2, '0')}/${now.year} '
          '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';

      final lines = <String>[
        'LAPORAN PROGRES PROYEK - TIMKERJA',
        '==================================================',
        'Board        : $boardTitle',
        'Periode      : $_selectedPeriod',
        'Dicetak pada : $dateStr',
        '',
        '1. RINGKASAN TUGAS',
        '--------------------------------------------------',
        'Total Tugas     : $totalTasks',
        'Selesai         : $completedCount ($percentInt%)',
        'Dalam Proses    : $inProgressCount',
        'Belum Dimulai   : $notStartedCount',
        '',
        '2. STATISTIK ANGGOTA',
        '--------------------------------------------------',
        if (memberStats.isEmpty)
          '- Belum ada data anggota.'
        else
          ...memberStats.map(
            (m) =>
                '- ${m['name']}: ${m['completed']}/${m['assigned']} selesai (${m['percent']}%)',
          ),
        '',
        '3. DAFTAR TUGAS',
        '--------------------------------------------------',
        if (tasks.isEmpty)
          '- Belum ada tugas pada periode ini.'
        else
          ...tasks.take(35).map((t) {
            final statusLabel = _isTaskCompleted(t)
                ? '[SELESAI]'
                : (_isTaskInProgress(t) ? '[PROSES]' : '[BELUM]');
            return '$statusLabel ${t['title']} (${t['listName'] ?? '-'})';
          }),
      ];

      final pdfBytes = _buildSimplePdfBytes(lines);

      Directory? targetDir;
      if (Platform.isAndroid) {
        final downloadDir = Directory('/storage/emulated/0/Download');
        if (await downloadDir.exists()) {
          targetDir = downloadDir;
        } else {
          targetDir = await getExternalStorageDirectory();
        }
      }
      targetDir ??= await getApplicationDocumentsDirectory();

      final safeTitle = boardTitle
          .replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_')
          .toLowerCase();
      final fileName = 'Laporan_${safeTitle}_${now.millisecondsSinceEpoch}.pdf';
      final file = File('${targetDir.path}/$fileName');
      await file.writeAsBytes(pdfBytes, flush: true);

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Laporan PDF tersimpan: $fileName'),
          backgroundColor: AppColors.primary,
          action: SnackBarAction(
            label: 'BUKA',
            textColor: Colors.white,
            onPressed: () => OpenFilex.open(file.path),
          ),
        ),
      );
      await OpenFilex.open(file.path);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Gagal mengekspor laporan PDF: $e'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isExporting = false);
    }
  }

  /// Menghasilkan file PDF 1.4 valid tanpa ketergantungan package eksternal tambahan
  List<int> _buildSimplePdfBytes(List<String> lines) {
    String escapePdf(String s) => s
        .replaceAll(r'\', r'\\')
        .replaceAll('(', r'\(')
        .replaceAll(')', r'\)')
        .replaceAll(RegExp(r'[^\x20-\x7E]'), '?');

    final contentBuf = StringBuffer()
      ..writeln('BT')
      ..writeln('/F1 10 Tf')
      ..writeln('14 TL')
      ..writeln('48 790 Td');

    for (int i = 0; i < lines.length; i++) {
      final line = escapePdf(lines[i]);
      if (i == 0) {
        contentBuf.writeln('($line) Tj');
      } else {
        contentBuf.writeln('T* ($line) Tj');
      }
    }
    contentBuf.writeln('ET');

    final streamBytes = latin1.encode(contentBuf.toString());

    final objects = <String>[
      '1 0 obj\n<< /Type /Catalog /Pages 2 0 R >>\nendobj\n',
      '2 0 obj\n<< /Type /Pages /Kids [3 0 R] /Count 1 >>\nendobj\n',
      '3 0 obj\n<< /Type /Page /Parent 2 0 R /MediaBox [0 0 595 842] /Contents 4 0 R /Resources << /Font << /F1 5 0 R >> >> >>\nendobj\n',
      '4 0 obj\n<< /Length ${streamBytes.length} >>\nstream\n${latin1.decode(streamBytes)}\nendstream\nendobj\n',
      '5 0 obj\n<< /Type /Font /Subtype /Type1 /BaseFont /Courier >>\nendobj\n',
    ];

    final out = <int>[];
    out.addAll(latin1.encode('%PDF-1.4\n'));
    final offsets = <int>[0];
    for (final obj in objects) {
      offsets.add(out.length);
      out.addAll(latin1.encode(obj));
    }

    final xrefStart = out.length;
    out.addAll(latin1.encode('xref\n0 ${objects.length + 1}\n'));
    out.addAll(latin1.encode('0000000000 65535 f \n'));
    for (int i = 1; i <= objects.length; i++) {
      out.addAll(
        latin1.encode('${offsets[i].toString().padLeft(10, '0')} 00000 n \n'),
      );
    }
    out.addAll(
      latin1.encode(
        'trailer\n<< /Size ${objects.length + 1} /Root 1 0 R >>\nstartxref\n$xrefStart\n%%EOF',
      ),
    );
    return out;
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
          orElse: () => {'title': 'Board', 'members': []},
        );
        final String boardTitle = board['title']?.toString() ?? 'Board';
        final List rawMembers = (board['members'] as List?) ?? [];

        final now = DateTime.now();
        final boardTasks = AppDataController.instance.tasks
            .where((t) => t['boardId'].toString() == widget.boardId)
            .map((t) => Map<String, dynamic>.from(t as Map))
            .where((t) {
              if (_selectedPeriod == 'Semua Waktu') return true;
              final created = DateTime.tryParse(
                t['created_at']?.toString() ?? '',
              );
              if (created == null) return true;
              final diffDays = now.difference(created).inDays;
              if (_selectedPeriod == 'Minggu Ini') return diffDays <= 7;
              if (_selectedPeriod == 'Bulan Ini') return diffDays <= 30;
              return true;
            })
            .toList();

        final int totalTasks = boardTasks.length;
        final int completedCount = boardTasks.where(_isTaskCompleted).length;
        final int inProgressCount = boardTasks.where(_isTaskInProgress).length;
        final int notStartedCount =
            totalTasks - completedCount - inProgressCount;

        final double progressRatio = totalTasks == 0
            ? 0.0
            : (completedCount / totalTasks);
        final int progressPercent = (progressRatio * 100).round();

        // Hitung statistik riil per anggota board
        final List memberStats = rawMembers.map((m) {
          final mMap = Map<String, dynamic>.from(m as Map);
          final String uid = mMap['userId']?.toString() ?? '';
          final String name = mMap['name']?.toString() ?? 'Anggota';

          final assignedTasks = boardTasks.where((t) {
            final tMembers = (t['members'] as List?) ?? [];
            return tMembers.any((tm) {
              if (tm is! Map) return false;
              if (uid.isNotEmpty && tm['userId']?.toString() == uid) {
                return true;
              }
              return (tm['name']?.toString() ?? '').toLowerCase() ==
                  name.toLowerCase();
            });
          }).toList();

          final int assigned = assignedTasks.length;
          final int done = assignedTasks.where(_isTaskCompleted).length;
          final int pct = assigned == 0 ? 0 : ((done / assigned) * 100).round();

          return {
            'name': name,
            'initial': _getInitials(name),
            'assigned': assigned,
            'completed': done,
            'percent': pct,
          };
        }).toList();

        memberStats.sort(
          (a, b) => (b['assigned'] as int).compareTo(a['assigned'] as int),
        );

        final displayedMembers = _showAllMembers
            ? memberStats
            : memberStats.take(4).toList();

        // Aktivitas terbaru riil dari tugas di board ini
        final List recentActivities = boardTasks.reversed.map((t) {
          final isDone = _isTaskCompleted(t);
          final isProg = _isTaskInProgress(t);
          final tMembers = (t['members'] as List?) ?? [];
          final actorName = tMembers.isNotEmpty && tMembers.first is Map
              ? (tMembers.first['name']?.toString() ?? 'Tim')
              : 'Anggota';

          return {
            'name': actorName,
            'action': isDone
                ? 'menyelesaikan tugas'
                : (isProg ? 'mengerjakan tugas' : 'menambahkan tugas'),
            'task': '${t['title']} (${t['listName'] ?? '-'})',
            'time': t['dueDate']?.toString() ?? 'Aktif',
            'type': isDone ? 'complete' : (isProg ? 'move' : 'add'),
          };
        }).toList();

        final displayedActivities = _showAllActivities
            ? recentActivities
            : recentActivities.take(4).toList();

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
              // 1. HEADER RINGKASAN PROYEK
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Ringkasan Proyek',
                    style: AppTextStyles.screenTitle.copyWith(fontSize: 16),
                  ),
                  InkWell(
                    onTap: _selectPeriod,
                    borderRadius: BorderRadius.circular(8),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: AppColors.borderLight),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.calendar_today_outlined,
                            size: 12,
                            color: AppColors.primary,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            _selectedPeriod,
                            style: AppTextStyles.cardSubtitle.copyWith(
                              fontSize: 11,
                              color: AppColors.primary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(width: 4),
                          const Icon(
                            Icons.keyboard_arrow_down_rounded,
                            size: 14,
                            color: AppColors.primary,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // 2. KARTU METRIK TUGAS (4 Kolom)
              Row(
                children: [
                  Expanded(
                    child: _buildMetricCard(
                      icon: Icons.assignment_outlined,
                      count: '$totalTasks',
                      label: 'Total Tugas',
                      color: AppColors.primary,
                      bgColor: AppColors.primary.withOpacity(0.14),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _buildMetricCard(
                      icon: Icons.check_rounded,
                      count: '$completedCount',
                      label: 'Selesai',
                      color: const Color(0xFF16A34A),
                      bgColor: const Color(0xFF16A34A).withOpacity(0.14),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _buildMetricCard(
                      icon: Icons.access_time_rounded,
                      count: '$inProgressCount',
                      label: 'Dalam Proses',
                      color: const Color(0xFF3B82F6),
                      bgColor: const Color(0xFF3B82F6).withOpacity(0.14),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _buildMetricCard(
                      icon: Icons.more_horiz_rounded,
                      count: '$notStartedCount',
                      label: 'Belum Dimulai',
                      color: AppColors.textMuted,
                      bgColor: AppColors.surfaceMuted,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),

              // 3. PROGRESS BOARD & DONUT CHART
              Text(
                'Progress Board',
                style: AppTextStyles.cardTitle.copyWith(fontSize: 14),
              ),
              const SizedBox(height: 12),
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
                    Expanded(
                      flex: 4,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '$progressPercent%',
                            style: AppTextStyles.screenTitle.copyWith(
                              fontSize: 28,
                              color: AppColors.primary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Tugas selesai',
                            style: AppTextStyles.cardSubtitle.copyWith(
                              fontSize: 11,
                            ),
                          ),
                          const SizedBox(height: 12),
                          _buildLinearProgressBar(
                            progressRatio,
                            AppColors.primary,
                            height: 8,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      flex: 5,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          SizedBox(
                            width: 64,
                            height: 64,
                            child: Stack(
                              alignment: Alignment.center,
                              children: [
                                CustomPaint(
                                  size: const Size(64, 64),
                                  painter: _DonutChartPainter(
                                    completed: completedCount,
                                    inProgress: inProgressCount,
                                    notStarted: notStartedCount,
                                    emptyColor: AppColors.surfaceMuted,
                                  ),
                                ),
                                Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      '$completedCount/$totalTasks',
                                      style: AppTextStyles.cardTitle.copyWith(
                                        fontSize: 11,
                                      ),
                                    ),
                                    Text(
                                      'Tugas',
                                      style: AppTextStyles.cardSubtitle
                                          .copyWith(fontSize: 9),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                _buildLegendItem(
                                  AppColors.primary,
                                  'Selesai',
                                  '$completedCount',
                                ),
                                const SizedBox(height: 6),
                                _buildLegendItem(
                                  const Color(0xFF3B82F6),
                                  'Dalam Proses',
                                  '$inProgressCount',
                                ),
                                const SizedBox(height: 6),
                                _buildLegendItem(
                                  AppColors.textMuted,
                                  'Belum Dimulai',
                                  '$notStartedCount',
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),

              // 4. STATISTIK ANGGOTA
              _buildSectionHeader(
                'Statistik Anggota',
                Icons.people_outline_rounded,
                actionLabel: memberStats.length > 4
                    ? (_showAllMembers ? 'Ringkas' : 'Lihat Semua')
                    : null,
                onSeeAll: () =>
                    setState(() => _showAllMembers = !_showAllMembers),
              ),
              const SizedBox(height: 12),
              Container(
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: AppRadius.roundedLg,
                  border: Border.all(color: AppColors.borderLight, width: 1.2),
                  boxShadow: const [AppShadows.card],
                ),
                child: Column(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceMuted.withOpacity(0.6),
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(16),
                        ),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            flex: 4,
                            child: Text(
                              'Nama',
                              style: AppTextStyles.cardTitle.copyWith(
                                fontSize: 10,
                                color: AppColors.primary,
                              ),
                            ),
                          ),
                          Expanded(
                            flex: 3,
                            child: Center(
                              child: Text(
                                'Ditugaskan',
                                style: AppTextStyles.cardTitle.copyWith(
                                  fontSize: 10,
                                  color: AppColors.primary,
                                ),
                              ),
                            ),
                          ),
                          Expanded(
                            flex: 2,
                            child: Center(
                              child: Text(
                                'Selesai',
                                style: AppTextStyles.cardTitle.copyWith(
                                  fontSize: 10,
                                  color: AppColors.primary,
                                ),
                              ),
                            ),
                          ),
                          Expanded(
                            flex: 3,
                            child: Text(
                              'Persentase',
                              style: AppTextStyles.cardTitle.copyWith(
                                fontSize: 10,
                                color: AppColors.primary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (displayedMembers.isEmpty)
                      Padding(
                        padding: const EdgeInsets.all(20),
                        child: Text(
                          'Belum ada data anggota pada board ini.',
                          style: AppTextStyles.cardSubtitle.copyWith(
                            fontSize: 12,
                          ),
                        ),
                      )
                    else
                      ...List.generate(displayedMembers.length, (index) {
                        final stat = displayedMembers[index];
                        return Column(
                          children: [
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 12,
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    flex: 4,
                                    child: Row(
                                      children: [
                                        CircleAvatar(
                                          radius: 12,
                                          backgroundColor: AppColors.primary,
                                          child: Text(
                                            stat['initial'].toString(),
                                            style: const TextStyle(
                                              fontSize: 9,
                                              fontWeight: FontWeight.bold,
                                              color: Colors.white,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 6),
                                        Expanded(
                                          child: Text(
                                            stat['name'].toString(),
                                            style: AppTextStyles.cardTitle
                                                .copyWith(fontSize: 11),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Expanded(
                                    flex: 3,
                                    child: Center(
                                      child: Text(
                                        stat['assigned'].toString(),
                                        style: AppTextStyles.cardSubtitle
                                            .copyWith(fontSize: 11),
                                      ),
                                    ),
                                  ),
                                  Expanded(
                                    flex: 2,
                                    child: Center(
                                      child: Text(
                                        stat['completed'].toString(),
                                        style: AppTextStyles.cardSubtitle
                                            .copyWith(fontSize: 11),
                                      ),
                                    ),
                                  ),
                                  Expanded(
                                    flex: 3,
                                    child: Row(
                                      children: [
                                        Expanded(
                                          child: _buildLinearProgressBar(
                                            (stat['percent'] as int) / 100,
                                            AppColors.primary,
                                          ),
                                        ),
                                        const SizedBox(width: 4),
                                        SizedBox(
                                          width: 26,
                                          child: Text(
                                            '${stat['percent']}%',
                                            style: AppTextStyles.cardSubtitle
                                                .copyWith(fontSize: 9),
                                            textAlign: TextAlign.right,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (index < displayedMembers.length - 1)
                              Divider(height: 1, color: AppColors.borderLight),
                          ],
                        );
                      }),
                  ],
                ),
              ),
              const SizedBox(height: 24),

              // 5. AKTIVITAS TERBARU
              _buildSectionHeader(
                'Ringkasan Tugas Terbaru',
                Icons.access_time_rounded,
                actionLabel: recentActivities.length > 4
                    ? (_showAllActivities ? 'Ringkas' : 'Lihat Semua')
                    : null,
                onSeeAll: () =>
                    setState(() => _showAllActivities = !_showAllActivities),
              ),
              const SizedBox(height: 12),
              Container(
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: AppRadius.roundedLg,
                  border: Border.all(color: AppColors.borderLight, width: 1.2),
                  boxShadow: const [AppShadows.card],
                ),
                child: displayedActivities.isEmpty
                    ? Padding(
                        padding: const EdgeInsets.all(20),
                        child: Center(
                          child: Text(
                            'Belum ada aktivitas tugas di board ini.',
                            style: AppTextStyles.cardSubtitle.copyWith(
                              fontSize: 12,
                            ),
                          ),
                        ),
                      )
                    : Column(
                        children: List.generate(displayedActivities.length, (
                          index,
                        ) {
                          final act = displayedActivities[index];
                          final isComplete = act['type'] == 'complete';
                          final isMove = act['type'] == 'move';

                          return Column(
                            children: [
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 12,
                                ),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.all(6),
                                      decoration: BoxDecoration(
                                        color: isComplete
                                            ? const Color(0xFF16A34A)
                                                  .withOpacity(0.14)
                                            : (isMove
                                                  ? const Color(0xFF3B82F6)
                                                        .withOpacity(0.14)
                                                  : AppColors.primary
                                                        .withOpacity(0.14)),
                                        shape: BoxShape.circle,
                                      ),
                                      child: Icon(
                                        isComplete
                                            ? Icons.check_rounded
                                            : (isMove
                                                  ? Icons.sync_rounded
                                                  : Icons.add_rounded),
                                        size: 16,
                                        color: isComplete
                                            ? const Color(0xFF16A34A)
                                            : (isMove
                                                  ? const Color(0xFF3B82F6)
                                                  : AppColors.primary),
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          RichText(
                                            text: TextSpan(
                                              style: AppTextStyles.cardTitle
                                                  .copyWith(fontSize: 12),
                                              children: [
                                                TextSpan(
                                                  text: act['name'].toString(),
                                                ),
                                                TextSpan(
                                                  text: ' ${act['action']}',
                                                  style: const TextStyle(
                                                    fontWeight:
                                                        FontWeight.normal,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            act['task'].toString(),
                                            style: AppTextStyles.cardSubtitle
                                                .copyWith(fontSize: 11),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Text(
                                      act['time'].toString(),
                                      style: AppTextStyles.cardSubtitle
                                          .copyWith(
                                            fontSize: 10,
                                            color: AppColors.textMuted,
                                          ),
                                    ),
                                  ],
                                ),
                              ),
                              if (index < displayedActivities.length - 1)
                                Divider(
                                  height: 1,
                                  color: AppColors.borderLight,
                                  indent: 48,
                                  endIndent: 16,
                                ),
                            ],
                          );
                        }),
                      ),
              ),
              const SizedBox(height: 24),

              // 6. TOMBOL EKSPOR PDF ASLI
              OutlinedButton.icon(
                onPressed: _isExporting
                    ? null
                    : () => _exportPdfReport(
                        boardTitle: boardTitle,
                        totalTasks: totalTasks,
                        completedCount: completedCount,
                        inProgressCount: inProgressCount,
                        notStartedCount: notStartedCount,
                        percentInt: progressPercent,
                        memberStats: memberStats,
                        tasks: boardTasks,
                      ),
                icon: _isExporting
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          color: AppColors.primary,
                          strokeWidth: 2,
                        ),
                      )
                    : const Icon(Icons.download_rounded, size: 18),
                label: Text(
                  _isExporting
                      ? 'Menyiapkan Laporan PDF...'
                      : 'Ekspor Laporan PDF',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.primary,
                  backgroundColor: AppColors.surface,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  side: const BorderSide(color: AppColors.primary, width: 1.2),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Center(
                child: Text(
                  'Laporan akan disimpan ke folder Download perangkat',
                  style: AppTextStyles.cardSubtitle.copyWith(fontSize: 10),
                ),
              ),
              const SizedBox(height: 40),
            ],
          ),
        );
      },
    );
  }

  Widget _buildMetricCard({
    required IconData icon,
    required String count,
    required String label,
    required Color color,
    required Color bgColor,
  }) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.borderLight),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(color: bgColor, shape: BoxShape.circle),
            child: Icon(icon, size: 14, color: color),
          ),
          const SizedBox(height: 8),
          Text(count, style: AppTextStyles.cardTitle.copyWith(fontSize: 16)),
          const SizedBox(height: 2),
          Text(
            label,
            style: AppTextStyles.cardSubtitle.copyWith(fontSize: 9),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  Widget _buildSectionHeader(
    String title,
    IconData icon, {
    String? actionLabel,
    required VoidCallback onSeeAll,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Row(
          children: [
            Icon(icon, size: 18, color: AppColors.primary),
            const SizedBox(width: 8),
            Text(
              title,
              style: AppTextStyles.sectionTitle.copyWith(fontSize: 15),
            ),
          ],
        ),
        if (actionLabel != null)
          GestureDetector(
            onTap: onSeeAll,
            child: Row(
              children: [
                Text(
                  actionLabel,
                  style: const TextStyle(
                    color: AppColors.primary,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(width: 2),
                const Icon(
                  Icons.chevron_right_rounded,
                  size: 14,
                  color: AppColors.primary,
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildLinearProgressBar(
    double progress,
    Color color, {
    double height = 6,
  }) {
    return Container(
      height: height,
      decoration: BoxDecoration(
        color: AppColors.surfaceMuted,
        borderRadius: BorderRadius.circular(height / 2),
      ),
      child: FractionallySizedBox(
        alignment: Alignment.centerLeft,
        widthFactor: progress.clamp(0.0, 1.0),
        child: Container(
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(height / 2),
          ),
        ),
      ),
    );
  }

  Widget _buildLegendItem(Color color, String label, String count) {
    return Row(
      children: [
        Container(
          width: 6,
          height: 6,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 4),
        Expanded(
          child: Text(
            label,
            style: AppTextStyles.cardSubtitle.copyWith(fontSize: 9),
          ),
        ),
        Text(count, style: AppTextStyles.cardTitle.copyWith(fontSize: 10)),
      ],
    );
  }
}

class _DonutChartPainter extends CustomPainter {
  final int completed;
  final int inProgress;
  final int notStarted;
  final Color emptyColor;

  _DonutChartPainter({
    required this.completed,
    required this.inProgress,
    required this.notStarted,
    required this.emptyColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final Paint paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 10
      ..strokeCap = StrokeCap.butt;

    final Rect rect = Rect.fromLTWH(0, 0, size.width, size.height);
    final double total = (completed + inProgress + notStarted).toDouble();

    if (total == 0) {
      paint.color = emptyColor;
      canvas.drawArc(rect, 0, 2 * pi, false, paint);
      return;
    }

    double startAngle = -pi / 2;

    final double sweepCompleted = (completed / total) * 2 * pi;
    paint.color = AppColors.primary;
    canvas.drawArc(rect, startAngle, sweepCompleted, false, paint);
    startAngle += sweepCompleted;

    final double sweepInProgress = (inProgress / total) * 2 * pi;
    paint.color = const Color(0xFF3B82F6);
    canvas.drawArc(rect, startAngle, sweepInProgress, false, paint);
    startAngle += sweepInProgress;

    final double sweepNotStarted = (notStarted / total) * 2 * pi;
    paint.color = emptyColor;
    canvas.drawArc(rect, startAngle, sweepNotStarted, false, paint);
  }

  @override
  bool shouldRepaint(covariant _DonutChartPainter oldDelegate) =>
      oldDelegate.completed != completed ||
      oldDelegate.inProgress != inProgress ||
      oldDelegate.notStarted != notStarted ||
      oldDelegate.emptyColor != emptyColor;
}
