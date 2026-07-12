/// Satu entri jadwal ON/OFF untuk TANGGAL TERTENTU (bukan berulang harian).
/// Boleh ada beberapa entri untuk tanggal yang sama (mis. pagi/siang/sore).
///
/// Field disimpan sebagai ANGKA (bukan teks "25 Mei 2025") supaya firmware
/// (C++) bisa membandingkan tanggal hari-ini dengan mudah tanpa perlu
/// parsing nama bulan. Skema di Firebase:
/// `/jadwal_pompa/<pushId>` atau `/jadwal_pembersih/<pushId>` =
///   { year, month, day, onHour, onMinute, offHour, offMinute }
class JadwalItem {
  final String? key;
  final DateTime tanggal; // hanya bagian tahun/bulan/tanggal yang dipakai
  final int onHour;
  final int onMinute;
  final int offHour;
  final int offMinute;

  const JadwalItem({
    this.key,
    required this.tanggal,
    required this.onHour,
    required this.onMinute,
    required this.offHour,
    required this.offMinute,
  });

  factory JadwalItem.fromMap(String key, Map<dynamic, dynamic> map) {
    return JadwalItem(
      key: key,
      tanggal: DateTime(
        _toInt(map['year'], DateTime.now().year),
        _toInt(map['month'], 1),
        _toInt(map['day'], 1),
      ),
      onHour: _toInt(map['onHour'], 0),
      onMinute: _toInt(map['onMinute'], 0),
      offHour: _toInt(map['offHour'], 0),
      offMinute: _toInt(map['offMinute'], 0),
    );
  }

  Map<String, dynamic> toMap() => {
        'year': tanggal.year,
        'month': tanggal.month,
        'day': tanggal.day,
        'onHour': onHour,
        'onMinute': onMinute,
        'offHour': offHour,
        'offMinute': offMinute,
      };

  static int _toInt(dynamic v, int fallback) {
    if (v == null) return fallback;
    if (v is num) return v.toInt();
    return int.tryParse(v.toString()) ?? fallback;
  }

  static const _bulan = [
    'Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni',
    'Juli', 'Agustus', 'September', 'Oktober', 'November', 'Desember',
  ];

  String get tanggalLabel => '${tanggal.day} ${_bulan[tanggal.month - 1]} ${tanggal.year}';
  String get onLabel => '${onHour.toString().padLeft(2, '0')}:${onMinute.toString().padLeft(2, '0')}';
  String get offLabel => '${offHour.toString().padLeft(2, '0')}:${offMinute.toString().padLeft(2, '0')}';
}

/// Satu baris riwayat (History), dikirim firmware setiap kali status sebuah
/// pompa BERUBAH (ON, OFF, atau ditolak proteksi), dari path
/// `/history/<tandon|pembersih|penyiraman|alarm>`.
///
/// Catatan soal [timestamp]: firmware menyimpan epoch detik dari `time(nullptr)`
/// setelah `configTime(7*3600, ...)` (WIB). Artinya angka epoch yang tersimpan
/// SUDAH digeser +7 jam dari epoch UTC sebenarnya. Supaya jamnya tampil benar
/// tanpa geser dua kali, kita parse dengan `isUtc: true` dan TIDAK melakukan
/// konversi zona waktu tambahan di sisi aplikasi.
class HistoryEvent {
  final String? key;
  final DateTime timestamp;
  final String device;
  final String status;
  final String result;
  final String reason;

  const HistoryEvent({
    this.key,
    required this.timestamp,
    required this.device,
    required this.status,
    required this.result,
    required this.reason,
  });

  bool get ditolak => result.toUpperCase() == 'REJECTED';

  String get reasonText {
    switch (reason.toUpperCase()) {
      case 'LOW_BATTERY':
        return 'Baterai lemah';
      case 'OVERLOAD':
        return 'Beban berlebih';
      case 'TANK_FULL':
        return 'Tandon sudah penuh';
      default:
        return reason;
    }
  }

  factory HistoryEvent.fromMap(String key, Map<dynamic, dynamic> map) {
    final epoch = map['timestamp'];
    final seconds =
        epoch is num ? epoch.toInt() : int.tryParse(epoch?.toString() ?? '') ?? 0;
    return HistoryEvent(
      key: key,
      timestamp: DateTime.fromMillisecondsSinceEpoch(seconds * 1000, isUtc: true),
      device: map['device']?.toString() ?? '-',
      status: map['status']?.toString() ?? '-',
      result: map['result']?.toString() ?? '-',
      reason: map['reason']?.toString() ?? '-',
    );
  }

  String get formattedDateTime {
    const bulan = [
      'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
      'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des',
    ];
    final hh = timestamp.hour.toString().padLeft(2, '0');
    final mm = timestamp.minute.toString().padLeft(2, '0');
    return '${timestamp.day} ${bulan[timestamp.month - 1]} ${timestamp.year} • $hh:$mm';
  }
}