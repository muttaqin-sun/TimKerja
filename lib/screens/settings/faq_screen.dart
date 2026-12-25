import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';
import 'contact_support_screen.dart';
import 'report_problem_screen.dart';

/// FAQ dengan pola Accordion / Progressive Disclosure: hanya satu jawaban
/// terbuka pada satu waktu agar layar tetap ringkas dan mudah dipindai.
class FaqScreen extends StatefulWidget {
  const FaqScreen({super.key});

  @override
  State<FaqScreen> createState() => _FaqScreenState();
}

class _FaqEntry {
  const _FaqEntry({required this.question, required this.answer});

  final String question;
  final String answer;
}

const List<_FaqEntry> _faqs = [
  _FaqEntry(
    question: 'Apakah saya bisa berpindah peran?',
    answer:
        'Peran akun dipilih saat pendaftaran: Anggota Tim atau Pembuat Board/Manager. '
        'Saat ini peran akun belum bisa diubah sendiri dari aplikasi. Jika Anda perlu '
        'berpindah peran, hubungi kami melalui menu Hubungi Kami.\n\n'
        'Di dalam sebuah board, Pemilik/Admin board tetap bisa mengubah peran anggota '
        'lain menjadi Admin Board atau Anggota Biasa melalui Pengaturan Board → Anggota. '
        'Peran tersebut hanya berlaku di board itu saja.',
  ),
  _FaqEntry(
    question: 'Dari mana saya mendapatkan kode undangan?',
    answer:
        'Setiap board memiliki kode undangan unik yang dibuat otomatis oleh sistem. '
        'Pemilik/Admin dapat melihat dan menyalinnya di Pengaturan Board → Anggota '
        '(kartu "Kode Undangan Board") atau dari menu board.\n\n'
        'Bagikan kode tersebut ke rekan yang ingin bergabung. Mereka dapat membuka '
        'Home → ikon Gabung Board → tab "Pakai Kode", lalu memasukkan kode. Untuk board '
        'Private, permintaan bergabung dapat menunggu persetujuan pemilik board.',
  ),
  _FaqEntry(
    question: 'Apakah anggota bisa membuat task sendiri?',
    answer:
        'Bisa. Semua anggota board dapat menekan "+ Tambah Task" pada kolom yang '
        'diinginkan, selama kolom tersebut tidak dikunci oleh Admin. Anggota juga dapat '
        'menambahkan subtask, komentar, lampiran, dan mengubah status task sesuai alur '
        'kerja tim.\n\n'
        'Jika tombol tambah task tidak aktif, minta Admin membuka kunci kolom melalui '
        'Pengaturan Board → List.',
  ),
  _FaqEntry(
    question: 'Bagaimana kalau hasil kerja saya diminta revisi?',
    answer:
        'Anda akan menerima notifikasi dan status task berubah menjadi "Perlu Revisi". '
        'Buka detail task untuk membaca catatan dari Manager, lalu perbaiki pekerjaan '
        'Anda.\n\n'
        'Setelah selesai, tekan "Kirim Ulang Hasil Revisi". Task akan kembali menunggu '
        'validasi Manager. Jika sudah sesuai, Manager akan menyetujui dan status task '
        'menjadi selesai.',
  ),
  _FaqEntry(
    question: 'Di mana saya bisa melihat laporan proyek?',
    answer:
        'Buka board yang ingin dilihat, lalu pilih menu ⋮ → Pengaturan Board → tab '
        '"Laporan". Di sana tersedia ringkasan progres dan tombol untuk mengunduh '
        'laporan PDF. Anda juga bisa langsung memilih "Unduh Laporan PDF" dari menu '
        'board.\n\n'
        'File PDF akan disimpan ke folder Download perangkat.',
  ),
];

class _FaqScreenState extends State<FaqScreen> {
  int? _openIndex;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'FAQ',
          style: AppTextStyles.cardTitle.copyWith(fontSize: 18),
        ),
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: IconThemeData(color: AppColors.textPrimary),
      ),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: AppSpacing.screenPadding,
          children: [
            _buildIntroCard(),
            const SizedBox(height: 20),
            for (var i = 0; i < _faqs.length; i++) ...[
              _buildFaqTile(i),
              const SizedBox(height: 12),
            ],
            const SizedBox(height: 8),
            _buildHelpCard(context),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  Widget _buildIntroCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.primarySurface,
        borderRadius: AppRadius.roundedLg,
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: const BoxDecoration(
              color: AppColors.primary,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.quiz_outlined,
              color: Colors.white,
              size: 22,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Pertanyaan yang sering diajukan',
                  style: AppTextStyles.cardTitle.copyWith(fontSize: 14),
                ),
                const SizedBox(height: 2),
                Text(
                  'Ketuk pertanyaan untuk melihat jawabannya.',
                  style: AppTextStyles.cardSubtitle.copyWith(fontSize: 12),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFaqTile(int index) {
    final entry = _faqs[index];
    final isOpen = _openIndex == index;

    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: AppRadius.roundedLg,
        border: Border.all(
          color: isOpen ? AppColors.primary : AppColors.borderLight,
          width: isOpen ? 1.6 : 1.2,
        ),
        boxShadow: const [AppShadows.subtleBorder],
      ),
      child: Material(
        color: Colors.transparent,
        child: Semantics(
          button: true,
          expanded: isOpen,
          child: InkWell(
            onTap: () {
              setState(() => _openIndex = isOpen ? null : index);
            },
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 26,
                        height: 26,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: isOpen
                              ? AppColors.primary
                              : AppColors.primarySurface,
                          shape: BoxShape.circle,
                        ),
                        child: Text(
                          '${index + 1}',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: isOpen ? Colors.white : AppColors.primary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          entry.question,
                          style: AppTextStyles.inputText.copyWith(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w600,
                            height: 1.35,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      AnimatedRotation(
                        turns: isOpen ? 0.5 : 0,
                        duration: const Duration(milliseconds: 200),
                        child: Icon(
                          Icons.keyboard_arrow_down_rounded,
                          color: isOpen
                              ? AppColors.primary
                              : AppColors.textMuted,
                        ),
                      ),
                    ],
                  ),
                  AnimatedSize(
                    duration: const Duration(milliseconds: 220),
                    curve: Curves.easeInOut,
                    alignment: Alignment.topCenter,
                    child: isOpen
                        ? Padding(
                            padding: const EdgeInsets.only(top: 12, left: 38),
                            child: Text(
                              entry.answer,
                              style: AppTextStyles.cardSubtitle.copyWith(
                                fontSize: 13,
                                height: 1.6,
                              ),
                            ),
                          )
                        : const SizedBox(width: double.infinity),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHelpCard(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: AppRadius.roundedLg,
        border: Border.all(color: AppColors.borderLight, width: 1.2),
        boxShadow: const [AppShadows.subtleBorder],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.support_agent_rounded,
                color: AppColors.primary,
                size: 22,
              ),
              const SizedBox(width: 8),
              Text(
                'Masih butuh bantuan?',
                style: AppTextStyles.cardTitle.copyWith(fontSize: 14),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Tim kami siap membantu. Kirim pertanyaan atau laporkan masalah '
            'yang Anda temui melalui menu di bawah ini.',
            style: AppTextStyles.cardSubtitle.copyWith(height: 1.5),
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const ContactSupportScreen(),
                  ),
                );
              },
              icon: const Icon(Icons.chat_rounded, size: 18),
              label: const Text('Hubungi Kami'),
            ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const ReportProblemScreen(),
                  ),
                );
              },
              icon: const Icon(Icons.bug_report_rounded, size: 18),
              label: const Text('Laporkan Masalah'),
            ),
          ),
        ],
      ),
    );
  }
}
