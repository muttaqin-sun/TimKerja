import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../data/app_data.dart';
import '../../../../main.dart';
import '../../../../theme/app_theme.dart';

class MembersTab extends StatefulWidget {
  final String boardId;
  final bool isManager;

  const MembersTab({super.key, required this.boardId, required this.isManager});

  @override
  State<MembersTab> createState() => _MembersTabState();
}

class _MembersTabState extends State<MembersTab> {
  List _members = [];
  bool _isLoading = true;
  bool _showAll = false;

  @override
  void initState() {
    super.initState();
    _fetchMembers();
  }

  Future<void> _fetchMembers() async {
    try {
      final rows = await supabase
          .from('board_members')
          .select('user_id, role, profiles(id, name, email, avatar_color)')
          .eq('board_id', widget.boardId);

      final List loaded = rows.map((row) {
        final prof = (row['profiles'] as Map?) ?? {};
        final String name = prof['name']?.toString() ?? 'Anggota';
        final String email = prof['email']?.toString() ?? '-';
        final int colorVal = prof['avatar_color'] is int
            ? prof['avatar_color'] as int
            : 0xFF00A896;
        final String rawRole = (row['role']?.toString() ?? 'Member').trim();
        final bool isAdminRole =
            rawRole.toLowerCase() == 'manager' ||
            rawRole.toLowerCase() == 'owner' ||
            rawRole.toLowerCase() == 'admin';

        return {
          'userId': row['user_id']?.toString() ?? '',
          'name': name,
          'email': email,
          'rawRole': rawRole,
          'roleLabel': isAdminRole ? 'Admin' : 'Anggota',
          'isAdmin': isAdminRole,
          'initial': _getInitials(name),
          'color': colorVal,
        };
      }).toList();

      // Sinkronkan ke state board lokal di AppDataController
      final boardIdx = AppDataController.instance.boards.indexWhere(
        (b) => b['id'].toString() == widget.boardId,
      );
      if (boardIdx != -1) {
        AppDataController.instance.boards[boardIdx]['members'] = loaded
            .map(
              (m) => {
                'userId': m['userId'],
                'name': m['name'],
                'email': m['email'],
                'color': m['color'],
                'role': m['rawRole'],
              },
            )
            .toList();
      }

      if (mounted) {
        setState(() {
          _members = loaded;
          _isLoading = false;
        });
      }
    } catch (_) {
      // Fallback ke data anggota di AppDataController jika query gagal
      final board = AppDataController.instance.boards.firstWhere(
        (b) => b['id'].toString() == widget.boardId,
        orElse: () => {'members': []},
      );
      final List raw = (board['members'] as List?) ?? [];
      if (mounted) {
        setState(() {
          _members = raw.map((m) {
            final map = Map<String, dynamic>.from(m as Map);
            final name = map['name']?.toString() ?? 'Anggota';
            final rawRole = map['role']?.toString() ?? 'Member';
            final isAdmin =
                rawRole.toLowerCase() == 'manager' ||
                rawRole.toLowerCase() == 'admin' ||
                rawRole.toLowerCase() == 'owner';
            return {
              'userId': map['userId']?.toString() ?? '',
              'name': name,
              'email': map['email']?.toString() ?? '-',
              'rawRole': rawRole,
              'roleLabel': isAdmin ? 'Admin' : 'Anggota',
              'isAdmin': isAdmin,
              'initial': _getInitials(name),
              'color': map['color'] is int ? map['color'] : 0xFF00A896,
            };
          }).toList();
          _isLoading = false;
        });
      }
    }
  }

  String _getInitials(String name) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return '?';
    final parts = trimmed.split(RegExp(r'\s+'));
    if (parts.length > 1) {
      return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    }
    return trimmed.substring(0, 1).toUpperCase();
  }

  void _showInviteMemberModal(String boardCode) {
    final bool canInvite = AppDataController.instance.canInviteBoardMember(
      widget.boardId,
    );
    final emailCtrl = TextEditingController();
    bool isInviting = false;
    String? errorMessage;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            Future<void> inviteByEmail() async {
              if (!canInvite) {
                setModalState(() {
                  errorMessage = 'Anda tidak memiliki izin mengundang anggota ke board ini.';
                });
                return;
              }

              final email = emailCtrl.text.trim().toLowerCase();
              if (email.isEmpty) {
                setModalState(() => errorMessage = 'Masukkan email anggota.');
                return;
              }

              setModalState(() {
                isInviting = true;
                errorMessage = null;
              });

              try {
                final result = await AppDataController.instance
                    .inviteBoardMemberByEmail(widget.boardId, email);

                if (result['success'] != true) {
                  setModalState(() {
                    isInviting = false;
                    errorMessage =
                        result['message']?.toString() ??
                        'Gagal mengundang anggota.';
                  });
                  return;
                }

                await _fetchMembers();
                if (ctx.mounted) Navigator.pop(ctx);
                if (mounted) {
                  ScaffoldMessenger.of(this.context).showSnackBar(
                    SnackBar(
                      content: Text(
                        result['message']?.toString() ??
                            'Anggota berhasil ditambahkan ke board',
                      ),
                      backgroundColor: AppColors.primary,
                    ),
                  );
                }
              } catch (e) {
                setModalState(() {
                  isInviting = false;
                  errorMessage = 'Gagal mengundang anggota: $e';
                });
              }
            }

            return Padding(
              padding: EdgeInsets.fromLTRB(
                20,
                14,
                20,
                MediaQuery.of(context).viewInsets.bottom + 24,
              ),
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
                    'Undang Anggota ke Board',
                    style: AppTextStyles.screenTitle.copyWith(fontSize: 18),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Bagikan kode board atau tambahkan langsung melalui email akun TimKerja.',
                    style: AppTextStyles.cardSubtitle.copyWith(fontSize: 12),
                  ),
                  const SizedBox(height: 16),
                  // Kartu Kode Board
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.primary.withOpacity(0.12),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: AppColors.primary.withOpacity(0.3),
                      ),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.vpn_key_rounded,
                          color: AppColors.primary,
                          size: 20,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Kode Undangan Board',
                                style: AppTextStyles.cardSubtitle.copyWith(
                                  fontSize: 10,
                                ),
                              ),
                              Text(
                                boardCode.isNotEmpty ? boardCode : '-',
                                style: AppTextStyles.cardTitle.copyWith(
                                  fontSize: 15,
                                  color: AppColors.primary,
                                  letterSpacing: 1,
                                ),
                              ),
                            ],
                          ),
                        ),
                        TextButton.icon(
                          onPressed: () {
                            Clipboard.setData(ClipboardData(text: boardCode));
                            ScaffoldMessenger.of(this.context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'Kode board disalin ke clipboard',
                                ),
                                backgroundColor: AppColors.primary,
                              ),
                            );
                          },
                          icon: const Icon(Icons.copy_rounded, size: 16),
                          label: const Text('Salin'),
                        ),
                      ],
                    ),
                  ),
                  if (canInvite) ...[
                    const SizedBox(height: 18),
                    TextField(
                      controller: emailCtrl,
                      keyboardType: TextInputType.emailAddress,
                      style: AppTextStyles.inputText,
                      decoration: const InputDecoration(
                        labelText: 'Email Anggota',
                        hintText: 'contoh@email.com',
                        prefixIcon: Icon(Icons.email_outlined),
                      ),
                    ),
                    if (errorMessage != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        errorMessage!,
                        style: const TextStyle(
                          color: AppColors.error,
                          fontSize: 12,
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: isInviting ? null : inviteByEmail,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: isInviting
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  color: Colors.white,
                                  strokeWidth: 2,
                                ),
                              )
                            : const Text(
                                'Tambahkan Anggota',
                                style: TextStyle(fontWeight: FontWeight.bold),
                              ),
                      ),
                    ),
                  ],
                ],
              ),
            );
          },
        );
      },
    );
  }

  void _showMemberActionsModal(Map<String, dynamic> member) {
    final currentUserId =
        AppDataController.instance.currentUserProfile['id']?.toString() ?? '';
    final targetUserId = member['userId']?.toString() ?? '';

    if (!widget.isManager || targetUserId == currentUserId) return;

    final bool currentlyAdmin = member['isAdmin'] == true;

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
                member['name']?.toString() ?? 'Anggota',
                style: AppTextStyles.cardTitle.copyWith(fontSize: 16),
              ),
              Text(
                member['email']?.toString() ?? '',
                style: AppTextStyles.cardSubtitle.copyWith(fontSize: 12),
              ),
              const SizedBox(height: 14),
              ListTile(
                leading: const Icon(
                  Icons.admin_panel_settings_outlined,
                  color: AppColors.primary,
                ),
                title: Text(
                  currentlyAdmin
                      ? 'Ubah menjadi Anggota Biasa'
                      : 'Jadikan Admin Board',
                  style: AppTextStyles.inputText,
                ),
                onTap: () async {
                  Navigator.pop(ctx);
                  final nextRole = currentlyAdmin ? 'Member' : 'Manager';
                  await supabase
                      .from('board_members')
                      .update({'role': nextRole})
                      .eq('board_id', widget.boardId)
                      .eq('user_id', targetUserId);
                  await _fetchMembers();
                },
              ),
              Divider(height: 1, color: AppColors.borderLight),
              ListTile(
                leading: const Icon(
                  Icons.person_remove_outlined,
                  color: AppColors.error,
                ),
                title: const Text(
                  'Keluarkan dari Board',
                  style: TextStyle(
                    color: AppColors.error,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                onTap: () async {
                  Navigator.pop(ctx);
                  await supabase
                      .from('board_members')
                      .delete()
                      .eq('board_id', widget.boardId)
                      .eq('user_id', targetUserId);
                  await _fetchMembers();
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          '${member['name']} dikeluarkan dari board',
                        ),
                        backgroundColor: AppColors.primary,
                      ),
                    );
                  }
                },
              ),
            ],
          ),
        ),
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
          orElse: () => {'code': ''},
        );
        final String boardCode = board['code']?.toString() ?? '';

        final int totalCount = _members.length;
        final int adminCount = _members
            .where((m) => m['isAdmin'] == true)
            .length;
        final int regularCount = totalCount - adminCount;

        final displayedMembers = _showAll
            ? _members
            : _members.take(5).toList();
        final List pendingMembers = (board['pendingMembers'] as List?) ?? [];

        return RefreshIndicator(
          color: AppColors.primary,
          onRefresh: _fetchMembers,
          child: ListView(
            padding: const EdgeInsets.all(20),
            physics: const AlwaysScrollableScrollPhysics(
              parent: BouncingScrollPhysics(),
            ),
            children: [
              Text(
                'Ringkasan Anggota',
                style: AppTextStyles.screenTitle.copyWith(fontSize: 16),
              ),
              const SizedBox(height: 12),
              // 1. KARTU RINGKASAN
              Container(
                padding: const EdgeInsets.symmetric(
                  vertical: 16,
                  horizontal: 12,
                ),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.borderLight, width: 1.2),
                  boxShadow: const [AppShadows.card],
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: _buildSummaryStat(
                        Icons.groups_outlined,
                        '$totalCount',
                        'Total Anggota',
                      ),
                    ),
                    Container(
                      width: 1,
                      height: 36,
                      color: AppColors.borderLight,
                    ),
                    Expanded(
                      child: _buildSummaryStat(
                        Icons.workspace_premium_outlined,
                        '$adminCount',
                        'Admin',
                      ),
                    ),
                    Container(
                      width: 1,
                      height: 36,
                      color: AppColors.borderLight,
                    ),
                    Expanded(
                      child: _buildSummaryStat(
                        Icons.person_outline_rounded,
                        '$regularCount',
                        'Anggota',
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),

              if (widget.isManager && pendingMembers.isNotEmpty) ...[
                Text(
                  'Permintaan Bergabung (${pendingMembers.length})',
                  style: AppTextStyles.sectionTitle.copyWith(fontSize: 14),
                ),
                const SizedBox(height: 8),
                ...pendingMembers.map((req) {
                  final reqUserId = req['userId']?.toString() ?? '';
                  final reqName = req['name']?.toString() ?? 'Pengguna';
                  return Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: AppRadius.roundedMd,
                      border: Border.all(
                        color: AppColors.warning.withOpacity(0.5),
                      ),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                reqName,
                                style: AppTextStyles.cardTitle.copyWith(
                                  fontSize: 13,
                                ),
                              ),
                              Text(
                                'Ingin bergabung ke board Private ini',
                                style: AppTextStyles.cardSubtitle.copyWith(
                                  fontSize: 11,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: 'Tolak',
                          icon: const Icon(
                            Icons.close_rounded,
                            color: AppColors.error,
                          ),
                          onPressed: () =>
                              AppDataController.instance.respondJoinRequest(
                                boardId: widget.boardId,
                                targetUserId: reqUserId,
                                approve: false,
                              ),
                        ),
                        IconButton(
                          tooltip: 'Setujui',
                          icon: const Icon(
                            Icons.check_circle_rounded,
                            color: AppColors.success,
                          ),
                          onPressed: () =>
                              AppDataController.instance.respondJoinRequest(
                                boardId: widget.boardId,
                                targetUserId: reqUserId,
                                approve: true,
                              ),
                        ),
                      ],
                    ),
                  );
                }),
                const SizedBox(height: 16),
              ],

              // 2. HEADER DAFTAR ANGGOTA
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Daftar Anggota',
                    style: AppTextStyles.screenTitle.copyWith(fontSize: 16),
                  ),
                  OutlinedButton.icon(
                    onPressed: () {
                      if (!AppDataController.instance.canInviteBoardMember(
                        widget.boardId,
                      )) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text(
                              'Anda tidak memiliki izin mengundang anggota ke board ini.',
                            ),
                          ),
                        );
                        return;
                      }
                      _showInviteMemberModal(boardCode);
                    },
                    icon: const Icon(Icons.add, size: 16),
                    label: const Text(
                      'Undang Anggota',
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
                        borderRadius: BorderRadius.circular(20),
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
              const SizedBox(height: 12),

              // 3. KARTU LIST ANGGOTA
              if (_isLoading)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 40),
                  child: Center(
                    child: CircularProgressIndicator(color: AppColors.primary),
                  ),
                )
              else
                Container(
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: AppColors.borderLight,
                      width: 1.2,
                    ),
                    boxShadow: const [AppShadows.card],
                  ),
                  child: Column(
                    children: [
                      ...List.generate(displayedMembers.length, (index) {
                        final member = displayedMembers[index];
                        return Column(
                          children: [
                            InkWell(
                              onTap: () => _showMemberActionsModal(member),
                              child: _buildMemberRow(
                                name: member['name'],
                                email: member['email'],
                                role: member['roleLabel'],
                                isAdmin: member['isAdmin'] == true,
                                initial: member['initial'],
                                color: Color(member['color'] as int),
                              ),
                            ),
                            if (index < displayedMembers.length - 1 ||
                                _members.length > 5)
                              Divider(height: 1, color: AppColors.borderLight),
                          ],
                        );
                      }),
                      if (_members.length > 5)
                        InkWell(
                          onTap: () => setState(() => _showAll = !_showAll),
                          borderRadius: const BorderRadius.vertical(
                            bottom: Radius.circular(16),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(16.0),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  _showAll
                                      ? 'Tampilkan lebih ringkas'
                                      : 'Lihat semua anggota (${_members.length})',
                                  style: const TextStyle(
                                    color: AppColors.primary,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                Icon(
                                  _showAll
                                      ? Icons.keyboard_arrow_up_rounded
                                      : Icons.chevron_right_rounded,
                                  color: AppColors.textMuted,
                                  size: 20,
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              const SizedBox(height: 40),
            ],
          ),
        );
      },
    );
  }

  Widget _buildSummaryStat(IconData icon, String value, String label) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, color: AppColors.primary, size: 24),
        const SizedBox(height: 6),
        Text(
          value,
          style: AppTextStyles.screenTitle.copyWith(fontSize: 18, height: 1),
        ),
        const SizedBox(height: 2),
        Text(label, style: AppTextStyles.cardSubtitle.copyWith(fontSize: 10)),
      ],
    );
  }

  Widget _buildMemberRow({
    required String name,
    required String email,
    required String role,
    required bool isAdmin,
    required String initial,
    required Color color,
  }) {
    final badgeColor = isAdmin ? AppColors.primary : const Color(0xFF16A34A);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: [
          CircleAvatar(
            backgroundColor: color.withOpacity(0.16),
            radius: 20,
            child: Text(
              initial,
              style: TextStyle(
                color: color,
                fontWeight: FontWeight.bold,
                fontSize: 16,
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  style: AppTextStyles.cardTitle.copyWith(fontSize: 14),
                ),
                Text(
                  email,
                  style: AppTextStyles.cardSubtitle.copyWith(fontSize: 12),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            decoration: BoxDecoration(
              color: badgeColor.withOpacity(0.14),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              role,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.bold,
                color: badgeColor,
              ),
            ),
          ),
          if (widget.isManager) ...[
            const SizedBox(width: 6),
            Icon(
              Icons.chevron_right_rounded,
              color: AppColors.textMuted,
              size: 20,
            ),
          ],
        ],
      ),
    );
  }
}
