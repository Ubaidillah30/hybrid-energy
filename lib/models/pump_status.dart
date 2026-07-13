import 'dart:convert';

/// Status aktual sebuah pompa, dikirim device lewat topic
/// `pompa-cerdas/<pompa>/status`, contoh payload:
/// ```json
/// {"status":"ON","result":"SUCCESS","reason":"-"}
/// ```
class PumpStatus {
  final bool isOn;
  final String result; // "SUCCESS" / "REJECTED"
  final String reason; // "LOW_BATTERY" / "OVERLOAD" / "TANK_FULL" / "-"

  const PumpStatus({
    this.isOn = false,
    this.result = '-',
    this.reason = '-',
  });

  bool get ditolak => result.toUpperCase() == 'REJECTED';

  /// Teks alasan yang enak dibaca manusia (untuk ditampilkan di SnackBar).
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

  factory PumpStatus.fromJsonString(String raw) {
    final cleaned = raw.replaceAll(RegExp(r',\s*}'), '}');
    final map = jsonDecode(cleaned) as Map<String, dynamic>;
    return PumpStatus(
      isOn: (map['status']?.toString().toUpperCase() ?? 'OFF') == 'ON',
      result: map['result']?.toString() ?? '-',
      reason: map['reason']?.toString() ?? '-',
    );
  }
}