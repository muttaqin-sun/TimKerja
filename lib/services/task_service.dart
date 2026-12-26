import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../main.dart';

class TaskService {
  /// Mengambil semua list/kolom kanban untuk board tertentu
  static Future<List<Map<String, dynamic>>> fetchBoardLists(
    String boardId,
  ) async {
    try {
      final res = await supabase
          .from('board_lists')
          .select()
          .eq('board_id', boardId)
          .order('position', ascending: true);
      return List<Map<String, dynamic>>.from(res);
    } catch (e) {
      return [];
    }
  }

  /// Mengambil seluruh tasks untuk banyak board sekaligus dalam 1 query
  static Future<List<Map<String, dynamic>>> fetchTasksForBoards(
    List<String> boardIds,
  ) async {
    if (boardIds.isEmpty) return [];
    try {
      final res = await supabase
          .from('tasks')
          .select('''
            *,
            subtasks(id, title, is_done),
            task_comments(id, text, created_at, profiles(name, avatar_color)),
            task_attachments(id, name, url, type, created_at),
            task_members(id, user_id)
          ''')
          .inFilter('board_id', boardIds)
          .order('position', ascending: true)
          .order('created_at', ascending: true);

      return List<Map<String, dynamic>>.from(res);
    } catch (e) {
      debugPrint('ERROR fetchTasksForBoards: $e');
      return [];
    }
  }

  /// Membuat kolom list baru di board
  static Future<Map<String, dynamic>?> createBoardList({
    required String boardId,
    required String title,
    int position = 0,
  }) async {
    final res = await supabase
        .from('board_lists')
        .insert({'board_id': boardId, 'title': title, 'position': position})
        .select()
        .single();
    return Map<String, dynamic>.from(res);
  }

  /// Rename kolom list
  static Future<bool> renameBoardList({
    required String boardId,
    required String oldTitle,
    required String newTitle,
  }) async {
    try {
      await supabase
          .from('board_lists')
          .update({'title': newTitle})
          .eq('board_id', boardId)
          .eq('title', oldTitle);

      // Sinkronkan juga task yang ada di kolom tersebut
      await supabase
          .from('tasks')
          .update({'list_name': newTitle})
          .eq('board_id', boardId)
          .eq('list_name', oldTitle);

      return true;
    } catch (e) {
      return false;
    }
  }

  /// Hapus kolom list beserta task di dalamnya
  static Future<void> deleteBoardList({
    required String boardId,
    required String title,
  }) async {
    // 1. Hapus semua task di dalam list ini terlebih dahulu (mencegah error foreign key)
    await supabase
        .from('tasks')
        .delete()
        .eq('board_id', boardId)
        .eq('list_name', title);

    // 2. Hapus kolom list dan verifikasi dengan .select() bahwa baris benar-benar terhapus
    final deletedRows = await supabase
        .from('board_lists')
        .delete()
        .eq('board_id', boardId)
        .eq('title', title)
        .select();

    if (deletedRows.isEmpty) {
      throw Exception(
        'List "$title" tidak terhapus di database. Periksa policy RLS DELETE pada tabel board_lists.',
      );
    }
  }

  /// Kunci atau buka kunci kolom list
  static Future<bool> toggleBoardListLock({
    required String boardId,
    required String title,
    required bool isLocked,
  }) async {
    try {
      await supabase
          .from('board_lists')
          .update({'is_locked': isLocked})
          .eq('board_id', boardId)
          .eq('title', title);
      return true;
    } catch (e) {
      return false;
    }
  }

  /// Mengambil semua tasks untuk board tertentu lengkap dengan subtasks dan comments
  static Future<List<Map<String, dynamic>>> fetchTasksByBoard(
    String boardId,
  ) async {
    try {
      final response = await supabase
          .from('tasks')
          .select('''
            *,
            subtasks(id, title, is_done),
            task_comments(id, text, created_at, profiles(name, avatar_color)),
            task_attachments(id, name, url, type, created_at),
            task_members(id, user_id)
          ''')
          .eq('board_id', boardId)
          .order('position', ascending: true)
          .order('created_at', ascending: true);

      return List<Map<String, dynamic>>.from(response);
    } catch (e) {
      debugPrint('Error fetchTasksByBoard: $e');
      return [];
    }
  }

  /// Mengambil satu task berdasarkan ID (dipakai untuk deep-link notifikasi).
  static Future<Map<String, dynamic>?> fetchTaskById(String taskId) async {
    if (taskId.isEmpty) return null;
    try {
      final response = await supabase
          .from('tasks')
          .select('''
            *,
            subtasks(id, title, is_done),
            task_comments(id, text, created_at, profiles(name, avatar_color)),
            task_attachments(id, name, url, type, created_at),
            task_members(id, user_id)
          ''')
          .eq('id', taskId)
          .maybeSingle();

      return response == null ? null : Map<String, dynamic>.from(response);
    } catch (e) {
      debugPrint('ERROR fetchTaskById [$taskId]: $e');
      return null;
    }
  }

  /// Mengambil semua task yang ditugaskan ke user atau ada di board yang diikuti
  static Future<List<Map<String, dynamic>>> fetchAllUserTasks(
    String userId,
  ) async {
    try {
      // Ambil task dengan info board
      final res = await supabase
          .from('tasks')
          .select(
            '*, boards!inner(title, color board_members!inner(user_id)), subtasks(*)',
          )
          .eq('boards.board_members.user_id', userId)
          .order('created_at', ascending: false);

      return List<Map<String, dynamic>>.from(res);
    } catch (e) {
      return [];
    }
  }

  /// Mengambil lampiran terbaru khusus untuk 1 task
  static Future<List<Map<String, dynamic>>> fetchTaskAttachments(
    String taskId,
  ) async {
    try {
      final res = await supabase
          .from('task_attachments')
          .select()
          .eq('task_id', taskId)
          .order('created_at', ascending: true);
      return List<Map<String, dynamic>>.from(res);
    } catch (e) {
      return [];
    }
  }

  /// Menambah task baru ke dalam kolom list
  static Future<Map<String, dynamic>?> createTask({
    required String boardId,
    required String title,
    required String listName,
    required String userId,
    int position = 0,
  }) async {
    try {
      final res = await supabase
          .from('tasks')
          .insert({
            'board_id': boardId,
            'title': title,
            'list_name': listName,
            'status': 'To Do',
            'priority': 'Low',
            'created_by': userId,
            'position': position,
            'is_done': false,
          })
          .select('*, subtasks(*), task_comments(*)')
          .single();

      print('DEBUG createTask [$boardId]: $res');
      return Map<String, dynamic>.from(res);
    } catch (e) {
      print('ERROR createTask [$boardId]: $e');
      rethrow;
    }
  }

  /// Memperbarui detail task (deskripsi, tanggal, status, cover, dll)
  static Future<bool> updateTaskDetails(
    String taskId,
    Map<String, dynamic> updates,
  ) async {
    try {
      final res = await supabase
          .from('tasks')
          .update(updates)
          .eq('id', taskId)
          .select();
      print('DEBUG updateTaskDetails [$taskId]: updates=$updates, result=$res');
      return res.isNotEmpty;
    } catch (e) {
      print('ERROR updateTaskDetails [$taskId]: $e');
      rethrow;
    }
  }

  /// Memindahkan task ke list lain atau reorder posisi
  static Future<bool> moveTask({
    required String taskId,
    required String targetListName,
    int? position,
  }) async {
    try {
      final Map<String, dynamic> payload = {'list_name': targetListName};
      if (position != null) {
        payload['position'] = position;
      }
      final res = await supabase
          .from('tasks')
          .update(payload)
          .eq('id', taskId)
          .select();
      print('DEBUG moveTask [$taskId]: $res');
      return res.isNotEmpty;
    } catch (e) {
      print('ERROR moveTask [$taskId]: $e');
      rethrow;
    }
  }

  /// Menyimpan urutan task dalam satu list ke kolom `position` Supabase.
  /// Mengembalikan true hanya jika seluruh task berhasil diperbarui.
  static Future<bool> saveTaskOrder({
    required String boardId,
    required List<String> orderedTaskIds,
  }) async {
    try {
      for (int i = 0; i < orderedTaskIds.length; i++) {
        final res = await supabase
            .from('tasks')
            .update({'position': i})
            .eq('id', orderedTaskIds[i])
            .eq('board_id', boardId)
            .select('id');
        if (res.isEmpty) return false;
      }
      return true;
    } catch (e) {
      debugPrint('ERROR saveTaskOrder [$boardId]: $e');
      return false;
    }
  }

  /// Mengubah status checklist task (selesai / belum)
  static Future<bool> toggleTaskCompletion(String taskId, bool isDone) async {
    try {
      final res = await supabase
          .from('tasks')
          .update({'is_done': isDone, 'status': isDone ? 'Done' : 'To Do'})
          .eq('id', taskId)
          .select();
      print('DEBUG toggleTaskCompletion [$taskId]: $res');
      return res.isNotEmpty;
    } catch (e) {
      print('ERROR toggleTaskCompletion [$taskId]: $e');
      rethrow;
    }
  }

  /// Menghapus task permanen
  static Future<bool> deleteTask(String taskId) async {
    try {
      final res = await supabase
          .from('tasks')
          .delete()
          .eq('id', taskId)
          .select();
      print('DEBUG deleteTask [$taskId]: $res');
      return res.isNotEmpty;
    } catch (e) {
      print('ERROR deleteTask [$taskId]: $e');
      rethrow;
    }
  }

  /// Menambah subtask baru
  static Future<Map<String, dynamic>?> addSubtask({
    required String taskId,
    required String title,
  }) async {
    try {
      final res = await supabase
          .from('subtasks')
          .insert({'task_id': taskId, 'title': title, 'is_done': false})
          .select()
          .single();
      print('DEBUG addSubtask [$taskId]: $res');
      return Map<String, dynamic>.from(res);
    } catch (e) {
      print('ERROR addSubtask [$taskId]: $e');
      rethrow;
    }
  }

  /// Toggle centang subtask
  static Future<bool> toggleSubtask(String subtaskId, bool isDone) async {
    try {
      final res = await supabase
          .from('subtasks')
          .update({'is_done': isDone})
          .eq('id', subtaskId)
          .select();
      print('DEBUG toggleSubtask [$subtaskId]: $res');
      return res.isNotEmpty;
    } catch (e) {
      print('ERROR toggleSubtask [$subtaskId]: $e');
      rethrow;
    }
  }

  /// Menghapus subtask
  static Future<bool> deleteSubtask(String subtaskId) async {
    try {
      final res = await supabase
          .from('subtasks')
          .delete()
          .eq('id', subtaskId)
          .select();
      print('DEBUG deleteSubtask [$subtaskId]: $res');
      return res.isNotEmpty;
    } catch (e) {
      print('ERROR deleteSubtask [$subtaskId]: $e');
      rethrow;
    }
  }

  /// Perbarui status tugas beserta hasil validasi / catatan revisi Manager
  static Future<bool> updateTaskReview({
    required String taskId,
    required String status,
    required bool isDone,
    required String reviewStatus,
    String? reviewNote,
  }) async {
    try {
      await supabase
          .from('tasks')
          .update({
            'status': status,
            'is_done': isDone,
            'review_status': reviewStatus,
            'review_note': reviewNote,
          })
          .eq('id', taskId);
      return true;
    } catch (e) {
      print('ERROR updateTaskReview [$taskId]: $e');
      return false;
    }
  }

  /// Menambah komentar pada task
  static Future<Map<String, dynamic>?> addComment({
    required String taskId,
    required String userId,
    required String text,
  }) async {
    try {
      final res = await supabase
          .from('task_comments')
          .insert({'task_id': taskId, 'user_id': userId, 'text': text})
          .select('*, profiles(name, avatar_color)')
          .single();
      print('DEBUG addComment [$taskId]: $res');
      return Map<String, dynamic>.from(res);
    } catch (e) {
      print('ERROR addComment [$taskId]: $e');
      rethrow;
    }
  }

  /// Upload file/foto ke Supabase Storage lalu simpan tautannya ke task_attachments
  static Future<Map<String, dynamic>?> uploadAndAttachFile({
    required String taskId,
    required File file,
    required String fileName,
    required String type, // 'image' atau 'file'
  }) async {
    final String ext = fileName.contains('.')
        ? fileName.split('.').last
        : 'bin';
    final String storagePath =
        '$taskId/${DateTime.now().millisecondsSinceEpoch}.$ext';

    // 1. Upload fisik berkas ke bucket 'task-attachments'
    await supabase.storage
        .from('task-attachments')
        .upload(
          storagePath,
          file,
          fileOptions: const FileOptions(upsert: true),
        );

    // 2. Ambil Public URL
    final String publicUrl = supabase.storage
        .from('task-attachments')
        .getPublicUrl(storagePath);

    // 3. Simpan catatan lampiran ke tabel task_attachments
    return await addTaskAttachment(
      taskId: taskId,
      name: fileName,
      url: publicUrl,
      type: type,
    );
  }

  /// Simpan lampiran (tautan maupun file) ke tabel task_attachments
  static Future<Map<String, dynamic>?> addTaskAttachment({
    required String taskId,
    required String name,
    String? url,
    String type = 'link',
  }) async {
    final response = await supabase
        .from('task_attachments')
        .insert({'task_id': taskId, 'name': name, 'url': url, 'type': type})
        .select()
        .single();
    return response;
  }

  /// Hapus lampiran dari database
  static Future<void> deleteTaskAttachment(String attachmentId) async {
    await supabase.from('task_attachments').delete().eq('id', attachmentId);
  }

  /// Tugaskan satu anggota board ke task.
  ///
  /// Mengembalikan `true` bila anggota sudah ada atau berhasil ditambahkan,
  /// dan `false` bila operasi database gagal (misalnya karena RLS/izin).
  static Future<bool> assignTaskMember({
    required String taskId,
    required String userId,
  }) async {
    if (userId.isEmpty) return false;
    try {
      final existing = await supabase
          .from('task_members')
          .select('id')
          .eq('task_id', taskId)
          .eq('user_id', userId)
          .maybeSingle();

      if (existing != null) return true;

      await supabase.from('task_members').insert({
        'task_id': taskId,
        'user_id': userId,
      });
      return true;
    } on PostgrestException catch (e) {
      // 23505 = unique violation, artinya anggota sudah terdaftar (misalnya
      // karena dua permintaan berjalan bersamaan).
      if (e.code == '23505') return true;
      debugPrint('ERROR assignTaskMember [$taskId]: $e');
      return false;
    } catch (e) {
      debugPrint('ERROR assignTaskMember [$taskId]: $e');
      return false;
    }
  }

  /// Lepas anggota dari task
  static Future<void> removeTaskMember({
    required String taskId,
    required String userId,
  }) async {
    await supabase
        .from('task_members')
        .delete()
        .eq('task_id', taskId)
        .eq('user_id', userId);
  }

  /// Mengambil daftar anggota yang saat ini ditugaskan pada task.
  /// Mengembalikan `null` jika query gagal agar pemanggil bisa membedakan
  /// antara "tidak ada anggota" dan "gagal memuat data".
  static Future<List<Map<String, dynamic>>?> fetchTaskMembers(
    String taskId,
  ) async {
    try {
      final res = await supabase
          .from('task_members')
          .select('id, user_id')
          .eq('task_id', taskId);
      return List<Map<String, dynamic>>.from(res);
    } catch (e) {
      debugPrint('ERROR fetchTaskMembers [$taskId]: $e');
      return null;
    }
  }

  /// Sinkronkan daftar anggota yang ditugaskan pada task ke tabel task_members.
  ///
  /// Memakai pola diff (insert yang baru, lalu delete yang dilepas) alih-alih
  /// delete-all + insert agar anggota lama tidak hilang jika insert gagal.
  /// Jika penghapusan gagal setelah insert, anggota baru di-rollback
  /// (best-effort) dan fungsi mengembalikan `false` agar UI bisa menampilkan
  /// error dan memuat ulang state dari server.
  static Future<bool> syncTaskMembers({
    required String taskId,
    required List<String> userIds,
  }) async {
    final Set<String> targetIds = userIds
        .map((id) => id.trim())
        .where((id) => id.isNotEmpty)
        .toSet();

    try {
      final existingRows = await supabase
          .from('task_members')
          .select('user_id')
          .eq('task_id', taskId);
      final Set<String> existingIds = existingRows
          .map((row) => row['user_id']?.toString() ?? '')
          .where((id) => id.isNotEmpty)
          .toSet();

      final List<String> toAdd = targetIds
          .difference(existingIds)
          .toList(growable: false);
      final List<String> toRemove = existingIds
          .difference(targetIds)
          .toList(growable: false);

      // 1. Tambahkan anggota baru terlebih dahulu. Jika langkah ini gagal,
      //    daftar anggota lama tetap utuh.
      if (toAdd.isNotEmpty) {
        final payloads = toAdd
            .map((uid) => {'task_id': taskId, 'user_id': uid})
            .toList();
        await supabase.from('task_members').insert(payloads);
      }

      // 2. Lepas anggota yang tidak lagi dipilih.
      if (toRemove.isNotEmpty) {
        try {
          await supabase
              .from('task_members')
              .delete()
              .eq('task_id', taskId)
              .inFilter('user_id', toRemove);
        } catch (e) {
          // Rollback anggota baru agar tidak ada penugasan tak terduga.
          if (toAdd.isNotEmpty) {
            try {
              await supabase
                  .from('task_members')
                  .delete()
                  .eq('task_id', taskId)
                  .inFilter('user_id', toAdd);
            } catch (rollbackError) {
              debugPrint(
                'ERROR syncTaskMembers rollback [$taskId]: $rollbackError',
              );
            }
          }
          debugPrint('ERROR syncTaskMembers delete [$taskId]: $e');
          return false;
        }
      }

      return true;
    } catch (e) {
      debugPrint('ERROR syncTaskMembers [$taskId]: $e');
      return false;
    }
  }
}
