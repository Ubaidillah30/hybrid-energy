import 'package:flutter/material.dart';
import '../models/schedule_models.dart';
import '../services/firebase_service.dart';
import '../theme/app_theme.dart';
import '../widgets/common_widgets.dart';

class HistoryJadwalScreen extends StatefulWidget {
  const HistoryJadwalScreen({super.key});

  @override
  State<HistoryJadwalScreen> createState() => _HistoryJadwalScreenState();
}

class _HistoryJadwalScreenState extends State<HistoryJadwalScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _tabController.addListener(() {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    return Column(
      children: [
        Container(
          margin: const EdgeInsets.fromLTRB(12, 12, 12, 0),
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: c.surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: c.border),
          ),
          child: TabBar(
            controller: _tabController,
            indicator: BoxDecoration(color: c.accent, borderRadius: BorderRadius.circular(11)),
            indicatorSize: TabBarIndicatorSize.tab,
            labelPadding: EdgeInsets.zero,
            labelColor: Colors.black,
            unselectedLabelColor: c.textSecondary,
            labelStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14.5),
            dividerColor: Colors.transparent,
            tabs: const [
              Tab(height: 46, text: 'HISTORY'),
              Tab(height: 46, text: 'JADWAL'),
            ],
          ),
        ),
        Expanded(
          // IndexedStack (bukan TabBarView) supaya halaman TIDAK PERNAH
          // dibongkar/dispose saat berpindah tab -- StreamBuilder di
          // dalamnya jadi tidak pernah kehilangan data yang sudah diterima.
          child: IndexedStack(
            index: _tabController.index,
            children: const [
              _HistoryTab(),
              _JadwalTab(),
            ],
          ),
        ),
      ],
    );
  }
}

// =====================================================================
// ========================= TAB HISTORY ==============================
// =====================================================================

class _HistoryTab extends StatelessWidget {
  const _HistoryTab();

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(12),
      children: const [
        _HistoryCard(device: 'tandon', title: 'RIWAYAT POMPA TANDON', icon: Icons.water_drop_outlined),
        SizedBox(height: 12),
        _HistoryCard(device: 'pembersih', title: 'RIWAYAT PEMBERSIH PANEL', icon: Icons.cleaning_services_outlined),
        SizedBox(height: 12),
        _HistoryCard(device: 'penyiraman', title: 'RIWAYAT PENYIRAMAN', icon: Icons.grass_outlined),
        SizedBox(height: 12),
        _HistoryCard(device: 'lampu', title: 'RIWAYAT LAMPU PENERANGAN', icon: Icons.lightbulb_outlined),
        SizedBox(height: 12),
        _HistoryCard(device: 'alarm', title: 'RIWAYAT PENOLAKAN (ALARM)', icon: Icons.warning_amber_outlined),
      ],
    );
  }
}

class _HistoryCard extends StatefulWidget {
  final String device;
  final String title;
  final IconData icon;

  const _HistoryCard({required this.device, required this.title, required this.icon});

  @override
  State<_HistoryCard> createState() => _HistoryCardState();
}

class _HistoryCardState extends State<_HistoryCard> {
  late final Stream<List<HistoryEvent>> _stream;

  @override
  void initState() {
    super.initState();
    _stream = FirebaseService.instance.streamHistory(widget.device);
  }

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    return SectionCard(
      title: widget.title,
      icon: widget.icon,
      child: StreamBuilder<List<HistoryEvent>>(
        stream: _stream,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Padding(
              padding: EdgeInsets.symmetric(vertical: 20),
              child: Center(child: CircularProgressIndicator()),
            );
          }
          if (snapshot.hasError) {
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text('Gagal memuat data: ${snapshot.error}',
                  style: TextStyle(color: c.danger, fontSize: 12)),
            );
          }
          final items = snapshot.data ?? [];
          if (items.isEmpty) {
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text('Belum ada riwayat.',
                  style: TextStyle(color: c.textSecondary, fontSize: 12.5)),
            );
          }
          final shown = items.take(15).toList();
          return Column(children: shown.map((e) => _historyRow(c, e)).toList());
        },
      ),
    );
  }

  Widget _historyRow(AppPalette c, HistoryEvent e) {
    final isOn = e.status.toUpperCase() == 'ON';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(e.formattedDateTime,
                    style: TextStyle(color: c.textPrimary, fontSize: 12.5, fontWeight: FontWeight.w600)),
                if (e.device.isNotEmpty && widget.device == 'alarm') ...[
                  const SizedBox(height: 2),
                  Text('Device: ${e.device}', style: TextStyle(color: c.textSecondary, fontSize: 11)),
                ],
                if (e.ditolak) ...[
                  const SizedBox(height: 2),
                  Text('Ditolak: ${e.reasonText}',
                      style: TextStyle(color: c.danger, fontSize: 11, fontWeight: FontWeight.w600)),
                ],
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: isOn ? c.accentSoft : c.surfaceAlt,
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              e.status,
              style: TextStyle(
                color: isOn ? c.accent : c.textSecondary,
                fontWeight: FontWeight.bold,
                fontSize: 11,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// =====================================================================
// ========================== TAB JADWAL ===============================
// =====================================================================
// Jadwal berbasis TANGGAL: bisa ada beberapa entri untuk tanggal yang sama
// (mis. pagi 06:00-07:00, siang 12:00-12:30, sore 17:00-18:00).

class _JadwalTab extends StatelessWidget {
  const _JadwalTab();

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(12),
      children: const [
        _JadwalListCard(
          device: 'pompa',
          title: 'JADWAL POMPA TANDON',
          icon: Icons.water_drop,
        ),
        SizedBox(height: 12),
        _JadwalListCard(
          device: 'pembersih',
          title: 'JADWAL PEMBERSIH PANEL',
          icon: Icons.cleaning_services,
        ),
        SizedBox(height: 12),
        _JadwalListCard(
          device: 'penyiraman',
          title: 'JADWAL PENYIRAMAN',
          icon: Icons.grass,
        ),
        SizedBox(height: 12),
        _JadwalListCard(
          device: 'lampu',
          title: 'JADWAL LAMPU PENERANGAN',
          icon: Icons.lightbulb,
        ),
        SizedBox(height: 12),
        _JadwalInfoNote(),
      ],
    );
  }
}

class _JadwalInfoNote extends StatelessWidget {
  const _JadwalInfoNote();

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: c.border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.info_outline, size: 16, color: c.textSecondary),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Jadwal di sini hanya berlaku kalau mode device terkait di halaman '
              'Dashboard sedang diset ke "Jadwal". Bisa tambah beberapa jadwal di '
              'tanggal yang sama (mis. pagi, siang, sore).',
              style: TextStyle(color: c.textSecondary, fontSize: 11.5, height: 1.4),
            ),
          ),
        ],
      ),
    );
  }
}

class _JadwalListCard extends StatefulWidget {
  final String device; // 'pompa' | 'pembersih' (menentukan path Firebase)
  final String title;
  final IconData icon;

  const _JadwalListCard({required this.device, required this.title, required this.icon});

  @override
  State<_JadwalListCard> createState() => _JadwalListCardState();
}

class _JadwalListCardState extends State<_JadwalListCard> {
  final FirebaseService _fs = FirebaseService.instance;
  late final Stream<List<JadwalItem>> _stream;

  @override
  void initState() {
    super.initState();
    _stream = widget.device == 'pompa' ? _fs.streamJadwalPompa() : _fs.streamJadwalPembersih();
  }

  Future<void> _hapus(String key) async {
    try {
      if (widget.device == 'pompa') {
        await _fs.deleteJadwalPompa(key);
      } else {
        await _fs.deleteJadwalPembersih(key);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Gagal menghapus: $e')));
      }
    }
  }

  void _confirmHapus(String key) {
    final c = AppColors.of(context);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: c.surface,
        title: Text('Hapus Jadwal', style: TextStyle(color: c.textPrimary)),
        content: Text('Yakin ingin menghapus jadwal ini?', style: TextStyle(color: c.textSecondary)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text('BATAL', style: TextStyle(color: c.textSecondary)),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              _hapus(key);
            },
            child: Text('HAPUS', style: TextStyle(color: c.danger)),
          ),
        ],
      ),
    );
  }

  Future<void> _tambahJadwal() async {
    final c = AppColors.of(context);
    DateTime? tanggal;
    TimeOfDay? mulai;
    TimeOfDay? selesai;
    bool saving = false;

    await showModalBottomSheet(
      context: context,
      backgroundColor: c.surface,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(18))),
      builder: (sheetContext) {
        return StatefulBuilder(builder: (sheetContext, setSheetState) {
          Future<void> pickTanggal() async {
            final now = DateTime.now();
            final picked = await showDatePicker(
              context: sheetContext,
              initialDate: tanggal ?? now,
              firstDate: DateTime(now.year - 1),
              lastDate: DateTime(now.year + 2),
            );
            if (picked != null) setSheetState(() => tanggal = picked);
          }

          Future<void> pickWaktu(bool isMulai) async {
            final picked = await showTimePicker(context: sheetContext, initialTime: TimeOfDay.now());
            if (picked != null) {
              setSheetState(() {
                if (isMulai) {
                  mulai = picked;
                } else {
                  selesai = picked;
                }
              });
            }
          }

          const bulan = [
            'Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni',
            'Juli', 'Agustus', 'September', 'Oktober', 'November', 'Desember',
          ];

          Widget box({required String label, required String value, required VoidCallback onTap, required IconData icon}) {
            return InkWell(
              onTap: onTap,
              borderRadius: BorderRadius.circular(8),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                decoration: BoxDecoration(
                  color: c.background,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: c.border),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(label, style: TextStyle(color: c.textSecondary, fontSize: 11)),
                          const SizedBox(height: 2),
                          Text(value, style: TextStyle(color: c.textPrimary, fontSize: 13, fontWeight: FontWeight.w600)),
                        ],
                      ),
                    ),
                    Icon(icon, size: 16, color: c.textSecondary),
                  ],
                ),
              ),
            );
          }

          return Padding(
            padding: EdgeInsets.only(
              left: 20, right: 20, top: 20,
              bottom: MediaQuery.of(sheetContext).viewInsets.bottom + 20,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Tambah Jadwal — ${widget.title}',
                    style: TextStyle(color: c.textPrimary, fontWeight: FontWeight.bold, fontSize: 15)),
                const SizedBox(height: 16),
                box(
                  label: 'Tanggal',
                  value: tanggal != null
                      ? '${tanggal!.day} ${bulan[tanggal!.month - 1]} ${tanggal!.year}'
                      : 'Pilih tanggal',
                  onTap: pickTanggal,
                  icon: Icons.calendar_today,
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: box(
                        label: 'Mulai',
                        value: mulai != null
                            ? '${mulai!.hour.toString().padLeft(2, '0')}:${mulai!.minute.toString().padLeft(2, '0')}'
                            : 'Pilih waktu',
                        onTap: () => pickWaktu(true),
                        icon: Icons.access_time,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: box(
                        label: 'Selesai',
                        value: selesai != null
                            ? '${selesai!.hour.toString().padLeft(2, '0')}:${selesai!.minute.toString().padLeft(2, '0')}'
                            : 'Pilih waktu',
                        onTap: () => pickWaktu(false),
                        icon: Icons.access_time,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: c.accent,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                    onPressed: saving
                        ? null
                        : () async {
                            if (tanggal == null || mulai == null || selesai == null) {
                              ScaffoldMessenger.of(sheetContext).showSnackBar(
                                const SnackBar(content: Text('Lengkapi tanggal, mulai, dan selesai')),
                              );
                              return;
                            }
                            setSheetState(() => saving = true);
                            final item = JadwalItem(
                              tanggal: tanggal!,
                              onHour: mulai!.hour,
                              onMinute: mulai!.minute,
                              offHour: selesai!.hour,
                              offMinute: selesai!.minute,
                            );
                            try {
                              if (widget.device == 'pompa') {
                                await _fs.addJadwalPompa(item);
                              } else {
                                await _fs.addJadwalPembersih(item);
                              }
                              if (sheetContext.mounted) Navigator.pop(sheetContext);
                            } catch (e) {
                              setSheetState(() => saving = false);
                              if (sheetContext.mounted) {
                                ScaffoldMessenger.of(sheetContext)
                                    .showSnackBar(SnackBar(content: Text('Gagal menyimpan: $e')));
                              }
                            }
                          },
                    child: saving
                        ? const SizedBox(
                            width: 18, height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2, color: Colors.black))
                        : const Text('SIMPAN', style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold)),
                  ),
                ),
              ],
            ),
          );
        });
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    return SectionCard(
      title: widget.title,
      icon: widget.icon,
      trailing: InkWell(
        onTap: _tambahJadwal,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          width: 26,
          height: 26,
          decoration: BoxDecoration(color: c.accent, borderRadius: BorderRadius.circular(8)),
          child: const Icon(Icons.add, color: Colors.black, size: 18),
        ),
      ),
      child: StreamBuilder<List<JadwalItem>>(
        stream: _stream,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Padding(
              padding: EdgeInsets.symmetric(vertical: 20),
              child: Center(child: CircularProgressIndicator()),
            );
          }
          if (snapshot.hasError) {
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text('Gagal memuat data: ${snapshot.error}',
                  style: TextStyle(color: c.danger, fontSize: 12)),
            );
          }
          final items = snapshot.data ?? [];
          if (items.isEmpty) {
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text('Belum ada jadwal. Tekan + untuk menambah.',
                  style: TextStyle(color: c.textSecondary, fontSize: 12.5)),
            );
          }
          return Column(
            children: [
              const TableHeaderRow(columns: ['Tanggal', 'Mulai', 'Selesai', 'Aksi'], flex: [2, 1, 1, 1]),
              const Divider(height: 16),
              ...items.map((it) => Padding(
                    padding: const EdgeInsets.symmetric(vertical: 7),
                    child: Row(
                      children: [
                        Expanded(
                          flex: 2,
                          child: Row(
                            children: [
                              Icon(Icons.calendar_today, size: 14, color: c.textSecondary),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(it.tanggalLabel,
                                    style: TextStyle(color: c.textPrimary, fontSize: 12.5)),
                              ),
                            ],
                          ),
                        ),
                        Expanded(
                          flex: 1,
                          child: Text(it.onLabel, style: TextStyle(color: c.textPrimary, fontSize: 12.5)),
                        ),
                        Expanded(
                          flex: 1,
                          child: Text(it.offLabel, style: TextStyle(color: c.textPrimary, fontSize: 12.5)),
                        ),
                        Expanded(
                          flex: 1,
                          child: IconButton(
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(),
                            icon: Icon(Icons.delete_outline, color: c.danger, size: 20),
                            onPressed: it.key == null ? null : () => _confirmHapus(it.key!),
                          ),
                        ),
                      ],
                    ),
                  )),
            ],
          );
        },
      ),
    );
  }
}