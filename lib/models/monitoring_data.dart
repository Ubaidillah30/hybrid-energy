import 'dart:convert';

/// Data monitoring realtime dari topic MQTT `pompa-cerdas/data`.
///
/// Contoh payload dari firmware:
/// ```json
/// {"vPanel":22.8,"vBattery":25.4,"vTurbin":24.6,"iTurbin":5.320,
///  "iPanel":4.150,"iLoad":6.250,"pTurbin":131.00,"pPanel":94.60,
///  "pLoad":158.00,"waterLevel":72.0,"batteryPercent":78,}
/// ```
/// Catatan: payload dari firmware punya trailing comma sebelum "}"
/// (tidak valid JSON standar) — makanya di [fromJsonString] string-nya
/// dibersihkan dulu sebelum di-decode, supaya tidak error.
class MonitoringData {
  final double vPanel;
  final double vBattery;
  final double vTurbin;
  final double iTurbin;
  final double iPanel;
  final double iLoad;
  final double pTurbin;
  final double pPanel;
  final double pLoad;
  final double waterLevel;
  final int batteryPercent;

  const MonitoringData({
    this.vPanel = 0,
    this.vBattery = 0,
    this.vTurbin = 0,
    this.iTurbin = 0,
    this.iPanel = 0,
    this.iLoad = 0,
    this.pTurbin = 0,
    this.pPanel = 0,
    this.pLoad = 0,
    this.waterLevel = 0,
    this.batteryPercent = 0,
  });

  factory MonitoringData.fromJsonString(String raw) {
    // Hilangkan trailing comma sebelum "}" (mis. `...,}` -> `...}`)
    // karena firmware mengirim JSON yang sedikit tidak standar.
    final cleaned = raw.replaceAll(RegExp(r',\s*}'), '}');
    final map = jsonDecode(cleaned) as Map<String, dynamic>;
    return MonitoringData(
      vPanel: _toDouble(map['vPanel']),
      vBattery: _toDouble(map['vBattery']),
      vTurbin: _toDouble(map['vTurbin']),
      iTurbin: _toDouble(map['iTurbin']),
      iPanel: _toDouble(map['iPanel']),
      iLoad: _toDouble(map['iLoad']),
      pTurbin: _toDouble(map['pTurbin']),
      pPanel: _toDouble(map['pPanel']),
      pLoad: _toDouble(map['pLoad']),
      waterLevel: _toDouble(map['waterLevel']),
      batteryPercent: _toInt(map['batteryPercent']),
    );
  }

  static double _toDouble(dynamic v) {
    if (v == null) return 0;
    if (v is num) return v.toDouble();
    return double.tryParse(v.toString()) ?? 0;
  }

  static int _toInt(dynamic v) {
    if (v == null) return 0;
    if (v is num) return v.toInt();
    return int.tryParse(v.toString()) ?? 0;
  }

  /// Status baterai sederhana berdasarkan persentase.
  String get batteryStatus {
    if (batteryPercent <= 20) return 'RENDAH';
    if (batteryPercent >= 95) return 'PENUH';
    return 'NORMAL';
  }
}