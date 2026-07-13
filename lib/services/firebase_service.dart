import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_database/firebase_database.dart';
import '../models/schedule_models.dart';

/// Struktur Firebase (disesuaikan PERSIS dengan yang dibaca/ditulis firmware):
///
/// /jadwal_pompa/<pushId>     : { year, month, day, onHour, onMinute, offHour, offMinute }
/// /jadwal_pembersih/<pushId> : { year, month, day, onHour, onMinute, offHour, offMinute }
///   -> firmware HANYA membaca node ini saat mode device terkait = "SCHEDULE"
///      (di-fetch tiap 30 detik, round-robin), lalu mencocokkan tanggal
///      hari-ini terhadap SEMUA entri (bisa lebih dari satu jam per hari,
///      mis. pagi/siang/sore).
///
/// /history/tandon/<pushId>     : { timestamp, device, status, result, reason }
/// /history/pembersih/<pushId>  : { timestamp, device, status, result, reason }
/// /history/penyiraman/<pushId> : { timestamp, device, status, result, reason }
/// /history/alarm/<pushId>      : sama, tapi khusus event yang REJECTED
///   -> ditulis firmware otomatis lewat HTTP POST tiap kali status pompa berubah.
class FirebaseService {
  FirebaseService._internal();
  static final FirebaseService instance = FirebaseService._internal();

  static const String databaseUrl =
      'https://hybrid-energy-7e9ea-default-rtdb.asia-southeast1.firebasedatabase.app';

  final DatabaseReference _root =
      FirebaseDatabase.instanceFor(app: Firebase.app(), databaseURL: databaseUrl).ref();

  // ================= JADWAL (list per tanggal) =================

  final Map<String, Stream<List<JadwalItem>>> _jadwalStreamCache = {};

  Stream<List<JadwalItem>> streamJadwalPompa() => _streamJadwal('jadwal_pompa');
  Stream<List<JadwalItem>> streamJadwalPembersih() => _streamJadwal('jadwal_pembersih');
  Stream<List<JadwalItem>> streamJadwalPenyiraman() => _streamJadwal('jadwal_penyiraman');
  Stream<List<JadwalItem>> streamJadwalLampu() => _streamJadwal('jadwal_lampu');

  Future<void> addJadwalPompa(JadwalItem item) => _pushJadwal('jadwal_pompa', item);
  Future<void> addJadwalPembersih(JadwalItem item) => _pushJadwal('jadwal_pembersih', item);
  Future<void> addJadwalPenyiraman(JadwalItem item) => _pushJadwal('jadwal_penyiraman', item);
  Future<void> addJadwalLampu(JadwalItem item) => _pushJadwal('jadwal_lampu', item);

  Future<void> deleteJadwalPompa(String key) =>
      _root.child('jadwal_pompa/$key').remove();
  Future<void> deleteJadwalPembersih(String key) =>
      _root.child('jadwal_pembersih/$key').remove();
  Future<void> deleteJadwalPenyiraman(String key) =>
      _root.child('jadwal_penyiraman/$key').remove();
  Future<void> deleteJadwalLampu(String key) =>
      _root.child('jadwal_lampu/$key').remove();

  Stream<List<JadwalItem>> _streamJadwal(String path) {
    return _jadwalStreamCache.putIfAbsent(path, () {
      return _root.child(path).onValue.map((event) {
        final data = event.snapshot.value;
        if (data == null) return <JadwalItem>[];
        final map = Map<dynamic, dynamic>.from(data as Map);
        final items = map.entries
            .map((e) => JadwalItem.fromMap(
                  e.key.toString(),
                  Map<dynamic, dynamic>.from(e.value as Map),
                ))
            .toList();
        // Urutkan berdasarkan tanggal lalu jam nyala.
        items.sort((a, b) {
          final cmp = a.tanggal.compareTo(b.tanggal);
          if (cmp != 0) return cmp;
          return (a.onHour * 60 + a.onMinute).compareTo(b.onHour * 60 + b.onMinute);
        });
        return items;
      }).asBroadcastStream();
    });
  }

  Future<void> _pushJadwal(String path, JadwalItem item) async {
    final newRef = _root.child(path).push();
    await newRef.set(item.toMap());
  }

  // ================= RIWAYAT (history, baca-saja / read-only) =================

  final Map<String, Stream<List<HistoryEvent>>> _historyStreamCache = {};

  /// [device] = 'tandon' | 'pembersih' | 'penyiraman' | 'lampu' | 'alarm'
  Stream<List<HistoryEvent>> streamHistory(String device) {
    return _historyStreamCache.putIfAbsent(device, () {
      return _root.child('history/$device').onValue.map((event) {
        final data = event.snapshot.value;
        if (data == null) return <HistoryEvent>[];
        final map = Map<dynamic, dynamic>.from(data as Map);
        final items = map.entries
            .map((e) => HistoryEvent.fromMap(
                  e.key.toString(),
                  Map<dynamic, dynamic>.from(e.value as Map),
                ))
            .toList();
        items.sort((a, b) => b.timestamp.compareTo(a.timestamp)); // terbaru dulu
        return items;
      }).asBroadcastStream();
    });
  }
}