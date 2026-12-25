import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../main.dart';

class BoardService {
  /// Default izin anggota biasa per board. Manager/Owner/Admin selalu lolos.
  /// Nilai ini harus sama dengan default kolom `allow_member_*` di Supabase.
  static const Map<String, bool> defaultMemberPermissions = {
    'create_card': true,
    'edit_card': true,
    'delete_card': false,
    'invite_member': false,
  };

  static const Map<String, String> _memberPermissionColumns = {
    'create_card': 'allow_member_create_card',
    'edit_card': 'allow_member_edit_card',
    'delete_card': 'allow_member_delete_card',
    'invite_member': 'allow_member_invite_member',
  };

  /// Membaca kolom izin dari baris tabel `boards` menjadi map yang dipakai UI.
  static Map<String, bool> memberPermissionsFromRow(
    Map<String, dynamic> boardRow,
  ) {
    final result = Map<String, bool>.from(defaultMemberPermissions);
    for (final entry in _memberPermissionColumns.entries) {
      final value = boardRow[entry.value];
      if (value is bool) result[entry.key] = value;
    }
    return result;
  }

  /// Menyimpan satu izin anggota ke tabel `boards`.
  static Future<bool> updateBoardMemberPermission({
    required String boardId,
    required String permission,
    required bool allowed,
  }) async {
    final column = _memberPermissionColumns[permission];
    if (column == null) return false;
    try {
      final res = await supabase
          .from('boards')
          .update({column: allowed})
          .eq('id', boardId)
          .select('id');
      return res.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  /// Menambah anggota berdasarkan email lewat RPC yang memeriksa izin
  /// `invite_member` di server (termasuk lookup profil yang dibatasi RLS).
  static Future<Map<String, dynamic>> inviteBoardMemberByEmail({
    required String boardId,
    required String email,
  }) async {
    try {
      final res = await supabase.rpc(
        'invite_board_member_by_email',
        params: {'p_board_id': boardId, 'p_email': email.trim().toLowerCase()},
      );
      if (res is Map) return Map<String, dynamic>.from(res);
      return {
        'success': false,
        'message': 'Respons server tidak valid saat mengundang anggota.',
      };
    } catch (e) {
      return {'success': false, 'message': 'Gagal mengundang anggota: $e'};
    }
  }

  /// Mengambil daftar board yang relevan dengan user dari Supabase
  /// - Jika 'Pembuat Board': mengambil semua board yang dia buat atau dia ikuti
  /// - Jika 'Anggota': mengambil semua board tempat dia terdaftar di board_members
  static Future<List<Map<String, dynamic>>> fetchUserBoards({
    required String userId,
    required String role,
  }) async {
    try {
      // 1. Ambil daftar board_id yang user ikuti dari board_members
      final memberRows = await supabase
          .from('board_members')
          .select('board_id, role')
          .eq('user_id', userId);

      final List<dynamic> memberList = memberRows as List<dynamic>;
      final memberBoardIds = memberList
          .map((m) => m['board_id'].toString())
          .toSet();

      // 2. Query tabel boards
      // Ambil board tempat user menjadi creator ATAU anggota
      var query = supabase
          .from('boards')
          .select(
            '*, profiles!boards_created_by_fkey(name, email, avatar_url), board_members(user_id, role, status, profiles(name, avatar_color)), board_lists(*), tasks(id)',
          )
          .order('created_at', ascending: false);

      final List<dynamic> allBoardsData = await query;

      // Filter board yang relevan
      final List<Map<String, dynamic>> result = [];
      for (var b in allBoardsData) {
        final boardId = b['id'].toString();
        final createdBy = b['created_by']?.toString();
        final isCreator = createdBy == userId;
        final isMember = memberBoardIds.contains(boardId);

        // Jika dia pembuat atau anggota dari board ini
        if (isCreator || isMember) {
          result.add(Map<String, dynamic>.from(b));
        }
      }

      return result;
    } catch (e) {
      // Fallback: query sederhana jika foreign key name berbeda
      try {
        final fallbackBoards = await supabase
            .from('boards')
            .select('*, board_members(user_id, role), board_lists(*)')
            .order('created_at', ascending: false);

        return List<Map<String, dynamic>>.from(fallbackBoards);
      } catch (_) {
        return [];
      }
    }
  }

  /// Membuat Board Baru
  static Future<Map<String, dynamic>?> createBoard({
    required String title,
    required String desc,
    required int color,
    required String privacy,
    required String userId,
    String? coverUrl,
  }) async {
    try {
      final res = await supabase
          .from('boards')
          .insert({
            'title': title,
            'description': desc,
            'color': color,
            'privacy': privacy,
            'created_by': userId,
          })
          .select()
          .single();

      final boardId = res['id'];

      // Pastikan member owner tercatat
      try {
        await supabase.from('board_members').upsert({
          'board_id': boardId,
          'user_id': userId,
          'role': 'Owner',
        });
      } catch (_) {}

      // Simpan cover secara terpisah agar pembuatan board tetap berhasil
      // meskipun kolom `cover_url` belum tersedia di database.
      if (coverUrl != null && coverUrl.isNotEmpty) {
        try {
          await supabase
              .from('boards')
              .update({'cover_url': coverUrl})
              .eq('id', boardId);
          res['cover_url'] = coverUrl;
        } catch (_) {}
      }

      return Map<String, dynamic>.from(res);
    } catch (e) {
      return null;
    }
  }

  /// Unggah gambar cover board ke bucket publik `board-covers`.
  static Future<String?> uploadBoardCover({
    required String userId,
    required Uint8List bytes,
    required String extension,
  }) async {
    try {
      final safeExt = extension
          .replaceAll(RegExp(r'[^a-zA-Z0-9]'), '')
          .toLowerCase();
      final ext = safeExt.isEmpty ? 'jpg' : safeExt;
      final fileName =
          '$userId/cover_${DateTime.now().millisecondsSinceEpoch}.$ext';

      await supabase.storage
          .from('board-covers')
          .uploadBinary(
            fileName,
            bytes,
            fileOptions: const FileOptions(upsert: true),
          );

      return supabase.storage.from('board-covers').getPublicUrl(fileName);
    } catch (_) {
      return null;
    }
  }

  /// Mengambil daftar board berstatus 'Public' untuk fitur eksplorasi tanpa kode
  static Future<List<Map<String, dynamic>>> fetchPublicBoards() async {
    try {
      final res = await supabase
          .from('boards')
          .select(
            '*, profiles:created_by(name), board_members(user_id, status)',
          )
          .eq('privacy', 'Public')
          .order('created_at', ascending: false);
      return List<Map<String, dynamic>>.from(res);
    } catch (e) {
      return [];
    }
  }

  /// Bergabung ke Board lewat Kode Unik
  static Future<Map<String, dynamic>> joinBoardByCode({
    required String code,
    required String userId,
  }) async {
    try {
      final cleanCode = code.trim().toUpperCase();

      // Cari board dengan kode tersebut
      final boardRes = await supabase
          .from('boards')
          .select()
          .eq('code', cleanCode)
          .maybeSingle();

      if (boardRes == null) {
        return {'success': false, 'message': 'Kode board tidak ditemukan.'};
      }

      final String boardId = boardRes['id'].toString();
      final String privacy = boardRes['privacy']?.toString() ?? 'Private';

      if (boardRes['created_by']?.toString() == userId) {
        return {'success': false, 'message': 'Anda adalah pembuat board ini.'};
      }

      // Cek apakah user sudah terdaftar di board tersebut
      final existingMember = await supabase
          .from('board_members')
          .select()
          .eq('board_id', boardId)
          .eq('user_id', userId)
          .maybeSingle();

      if (existingMember != null) {
        final currentStatus =
            existingMember['status']?.toString() ?? 'approved';
        if (currentStatus == 'pending') {
          return {
            'success': false,
            'message':
                'Permintaan bergabung Anda masih menunggu persetujuan Owner.',
          };
        }
        return {
          'success': false,
          'message': 'Anda sudah tergabung di board ini.',
        };
      }

      // Tentukan status berdasarkan visibilitas board
      final bool isPrivate = privacy == 'Private';
      final String initialStatus = isPrivate ? 'pending' : 'approved';

      // Tambahkan user sebagai member
      await supabase.from('board_members').insert({
        'board_id': boardId,
        'user_id': userId,
        'role': 'Member',
        'status': initialStatus,
      });

      return {
        'success': true,
        'pending': isPrivate,
        'boardId': boardId,
        'boardTitle': boardRes['title']?.toString() ?? 'Board',
        'ownerId': boardRes['created_by']?.toString() ?? '',
        'message': isPrivate
            ? 'Permintaan bergabung dikirim! Menunggu persetujuan Owner board.'
            : 'Berhasil bergabung ke Board!',
      };
    } catch (e) {
      return {'success': false, 'message': 'Gagal memproses permintaan: $e'};
    }
  }

  /// Langsung bergabung ke board berstatus 'Public' tanpa memerlukan kode
  static Future<Map<String, dynamic>> joinPublicBoard({
    required String boardId,
    required String userId,
  }) async {
    try {
      final existing = await supabase
          .from('board_members')
          .select('id')
          .eq('board_id', boardId)
          .eq('user_id', userId)
          .maybeSingle();

      if (existing != null) {
        return {
          'success': false,
          'message': 'Anda sudah tergabung di board ini.',
        };
      }

      await supabase.from('board_members').insert({
        'board_id': boardId,
        'user_id': userId,
        'role': 'Member',
        'status': 'approved',
      });

      return {
        'success': true,
        'message': 'Berhasil bergabung ke Board Publik!',
      };
    } catch (e) {
      return {'success': false, 'message': 'Gagal bergabung ke board: $e'};
    }
  }

  /// Owner menyetujui (approve) atau menolak (reject) permintaan gabung board Private
  static Future<void> respondJoinRequest({
    required String boardId,
    required String userId,
    required bool approve,
  }) async {
    if (approve) {
      await supabase
          .from('board_members')
          .update({'status': 'approved'})
          .eq('board_id', boardId)
          .eq('user_id', userId);
    } else {
      await supabase
          .from('board_members')
          .delete()
          .eq('board_id', boardId)
          .eq('user_id', userId);
    }
  }

  /// Update Pengaturan Board (Judul, Deskripsi, Privasi)
  static Future<bool> updateBoardSettings({
    required String boardId,
    required String title,
    required String desc,
    required String privacy,
  }) async {
    try {
      await supabase
          .from('boards')
          .update({'title': title, 'description': desc, 'privacy': privacy})
          .eq('id', boardId);
      return true;
    } catch (e) {
      return false;
    }
  }

  /// Hapus Board Permanen
  static Future<bool> deleteBoard(String boardId) async {
    try {
      await supabase.from('boards').delete().eq('id', boardId);
      return true;
    } catch (e) {
      return false;
    }
  }

  /// Keluar dari Board (khusus Anggota)
  static Future<bool> leaveBoard({
    required String boardId,
    required String userId,
  }) async {
    try {
      await supabase
          .from('board_members')
          .delete()
          .eq('board_id', boardId)
          .eq('user_id', userId);
      return true;
    } catch (e) {
      return false;
    }
  }
}
