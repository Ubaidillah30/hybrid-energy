import 'dart:async';
import 'package:mqtt_client/mqtt_client.dart';
import 'package:mqtt_client/mqtt_server_client.dart';
import '../models/monitoring_data.dart';
import '../models/pump_status.dart';

/// Nama mode untuk tiap pompa (dikirim sebagai payload teks biasa ke
/// topic `.../mode`, sesuai spesifikasi firmware).
class PompaMode {
  // Pompa Pengisi Tandon
  static const String tandonAuto = 'AUTO';
  static const String tandonManual = 'MANUAL';
  static const String tandonJadwal = 'SCHEDULE';

  // Pembersih Panel
  static const String pembersihManual = 'MANUAL';
  static const String pembersihJadwal = 'SCHEDULE';

  // Pompa Distribusi Penyiraman
  static const String penyiramanManual = 'MANUAL';
  static const String penyiramanJadwal = 'SCHEDULE';

  // Lampu Penerangan
  static const String lampuManual = 'MANUAL';
  static const String lampuJadwal = 'SCHEDULE';
}

/// Service untuk komunikasi MQTT ke broker publik `broker.emqx.io`.
///
/// Topic yang dipakai (sesuai firmware):
/// - `pompa-cerdas/data`               (subscribe, JSON monitoring)
/// - `pompa-cerdas/tandon/set`         (publish, "ON"/"OFF")
/// - `pompa-cerdas/tandon/mode`        (publish, "AUTO"/"MANUAL"/"SCHEDULE")
/// - `pompa-cerdas/tandon/status`      (subscribe, JSON status)
/// - `pompa-cerdas/pembersih/set`      (publish, "ON"/"OFF")
/// - `pompa-cerdas/pembersih/mode`     (publish, "MANUAL"/"SCHEDULE")
/// - `pompa-cerdas/pembersih/status`   (subscribe, JSON status)
/// - `pompa-cerdas/penyiraman/set`     (publish, "ON"/"OFF")
/// - `pompa-cerdas/penyiraman/mode`    (publish, "MANUAL"/"REQUEST")
/// - `pompa-cerdas/penyiraman/status`  (subscribe, JSON status)
class MqttService {
  MqttService._internal();
  static final MqttService instance = MqttService._internal();

  static const String _broker = 'broker.emqx.io';
  static const int _port = 1883;

  static const String topicData = 'pompa-cerdas/data';

  static const String topicTandonSet = 'pompa-cerdas/tandon/set';
  static const String topicTandonMode = 'pompa-cerdas/tandon/mode';
  static const String topicTandonStatus = 'pompa-cerdas/tandon/status';

  static const String topicPembersihSet = 'pompa-cerdas/pembersih/set';
  static const String topicPembersihMode = 'pompa-cerdas/pembersih/mode';
  static const String topicPembersihStatus = 'pompa-cerdas/pembersih/status';

  static const String topicPenyiramanSet = 'pompa-cerdas/penyiraman/set';
  static const String topicPenyiramanMode = 'pompa-cerdas/penyiraman/mode';
  static const String topicPenyiramanStatus = 'pompa-cerdas/penyiraman/status';

  static const String topicLampuSet = 'pompa-cerdas/lampu/set';
  static const String topicLampuMode = 'pompa-cerdas/lampu/mode';
  static const String topicLampuStatus = 'pompa-cerdas/lampu/status';

  MqttServerClient? _client;

  final StreamController<MonitoringData> _dataCtrl =
      StreamController<MonitoringData>.broadcast();
  final StreamController<PumpStatus> _tandonStatusCtrl =
      StreamController<PumpStatus>.broadcast();
  final StreamController<PumpStatus> _pembersihStatusCtrl =
      StreamController<PumpStatus>.broadcast();
  final StreamController<PumpStatus> _penyiramanStatusCtrl =
      StreamController<PumpStatus>.broadcast();
  final StreamController<PumpStatus> _lampuStatusCtrl =
      StreamController<PumpStatus>.broadcast();
  final StreamController<bool> _connectionCtrl = StreamController<bool>.broadcast();

  Stream<MonitoringData> get dataStream => _dataCtrl.stream;
  Stream<PumpStatus> get tandonStatusStream => _tandonStatusCtrl.stream;
  Stream<PumpStatus> get pembersihStatusStream => _pembersihStatusCtrl.stream;
  Stream<PumpStatus> get penyiramanStatusStream => _penyiramanStatusCtrl.stream;
  Stream<PumpStatus> get lampuStatusStream => _lampuStatusCtrl.stream;
  Stream<bool> get connectionStream => _connectionCtrl.stream;

  bool get isConnected =>
      _client?.connectionStatus?.state == MqttConnectionState.connected;

  Future<void> connect() async {
    if (_client != null &&
        _client!.connectionStatus?.state == MqttConnectionState.connected) {
      return;
    }

    final clientId =
        'hybrid_energy_${DateTime.now().millisecondsSinceEpoch}';
    final client = MqttServerClient.withPort(_broker, clientId, _port);
    client.logging(on: false);
    client.keepAlivePeriod = 30;
    client.autoReconnect = true;
    client.onConnected = () => _connectionCtrl.add(true);
    client.onDisconnected = () => _connectionCtrl.add(false);
    client.onAutoReconnect = () {};
    client.onSubscribed = (topic) {};

    final connMessage = MqttConnectMessage()
        .withClientIdentifier(clientId)
        .startClean()
        .withWillQos(MqttQos.atLeastOnce);
    client.connectionMessage = connMessage;

    _client = client;

    try {
      await client.connect();
    } catch (_) {
      client.disconnect();
      _connectionCtrl.add(false);
      return;
    }

    if (client.connectionStatus?.state == MqttConnectionState.connected) {
      _connectionCtrl.add(true);
      _subscribeAll();
      client.updates?.listen(_onMessage);
    } else {
      _connectionCtrl.add(false);
    }
  }

  void _subscribeAll() {
    _client?.subscribe(topicData, MqttQos.atMostOnce);
    _client?.subscribe(topicTandonStatus, MqttQos.atMostOnce);
    _client?.subscribe(topicPembersihStatus, MqttQos.atMostOnce);
    _client?.subscribe(topicPenyiramanStatus, MqttQos.atMostOnce);
    _client?.subscribe(topicLampuStatus, MqttQos.atMostOnce);
  }

  void _onMessage(List<MqttReceivedMessage<MqttMessage>> event) {
    for (final e in event) {
      final recMess = e.payload as MqttPublishMessage;
      final payload =
          MqttPublishPayload.bytesToStringAsString(recMess.payload.message);

      try {
        switch (e.topic) {
          case topicData:
            _dataCtrl.add(MonitoringData.fromJsonString(payload));
            break;
          case topicTandonStatus:
            _tandonStatusCtrl.add(PumpStatus.fromJsonString(payload));
            break;
          case topicPembersihStatus:
            _pembersihStatusCtrl.add(PumpStatus.fromJsonString(payload));
            break;
          case topicPenyiramanStatus:
            _penyiramanStatusCtrl.add(PumpStatus.fromJsonString(payload));
            break;
          case topicLampuStatus:
            _lampuStatusCtrl.add(PumpStatus.fromJsonString(payload));
            break;
        }
      } catch (_) {
        // Payload rusak/tidak sesuai format -> abaikan, tunggu update berikutnya.
      }
    }
  }

  void _publish(String topic, String payload) {
    final client = _client;
    if (client == null || client.connectionStatus?.state != MqttConnectionState.connected) {
      return;
    }
    final builder = MqttClientPayloadBuilder();
    builder.addString(payload);
    client.publishMessage(topic, MqttQos.atLeastOnce, builder.payload!);
  }

  // ================= Pompa Pengisi Tandon =================
  void setTandon(bool on) => _publish(topicTandonSet, on ? 'ON' : 'OFF');
  void setTandonMode(String mode) => _publish(topicTandonMode, mode);

  // ================= Pembersih Panel =================
  void setPembersih(bool on) => _publish(topicPembersihSet, on ? 'ON' : 'OFF');
  void setPembersihMode(String mode) => _publish(topicPembersihMode, mode);

  // ================= Pompa Distribusi Penyiraman =================
  void setPenyiraman(bool on) => _publish(topicPenyiramanSet, on ? 'ON' : 'OFF');
  void setPenyiramanMode(String mode) => _publish(topicPenyiramanMode, mode);

  // ================= Lampu Penerangan =================
  void setLampu(bool on) => _publish(topicLampuSet, on ? 'ON' : 'OFF');
  void setLampuMode(String mode) => _publish(topicLampuMode, mode);

  void disconnect() => _client?.disconnect();
}