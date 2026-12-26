import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Data yang dikirim dari formulir "Hubungi Kami" atau "Laporkan Masalah".
class SupportTicketDraft {
  const SupportTicketDraft({
    required this.type,
    required this.category,
    required this.subject,
    required this.message,
    this.steps,
    this.extraMetadata,
  });

  /// `contact` untuk Hubungi Kami, `bug` untuk Laporkan Masalah.
  final String type;
  final String category;
  final String subject;
  final String message;

  /// Langkah reproduksi (opsional, biasanya diisi pada laporan bug).
  final String? steps;

  /// Metadata tambahan yang ingin dicatat (opsional).
  final Map<String, dynamic>? extraMetadata;
}

/// Callback yang dapat diganti saat pengujian agar tidak memanggil jaringan.
typedef SupportTicketSender = Future<bool> Function(SupportTicketDraft ticket);

/// Layanan pengiriman tiket bantuan ke tabel Supabase `support_tickets`.
class SupportService {
  SupportService._();

  /// Versi aplikasi yang dicatat pada metadata tiket.
  /// Samakan dengan `version` di pubspec.yaml saat merilis versi baru.
  static const String appVersion = '1.2.0';

  static Future<bool> submitTicket(SupportTicketDraft ticket) async {
    try {
      final client = Supabase.instance.client;
      final userId = client.auth.currentUser?.id;

      await client.from('support_tickets').insert({
        if (userId != null) 'user_id': userId,
        'type': ticket.type,
        'category': ticket.category,
        'subject': ticket.subject.trim(),
        'message': ticket.message.trim(),
        if ((ticket.steps ?? '').trim().isNotEmpty)
          'steps': ticket.steps!.trim(),
        'metadata': <String, dynamic>{
          'platform': kIsWeb ? 'web' : defaultTargetPlatform.name,
          'app_version': appVersion,
          'submitted_at': DateTime.now().toIso8601String(),
          ...?ticket.extraMetadata,
        },
      });

      return true;
    } on PostgrestException catch (e) {
      debugPrint('SupportService.submitTicket gagal: ${e.message}');
      return false;
    } catch (e) {
      debugPrint('SupportService.submitTicket gagal: $e');
      return false;
    }
  }
}
