import 'dart:async';
import 'package:flutter/material.dart';
import '../models/monitoring_data.dart';
import '../models/pump_status.dart';
import '../services/mqtt_service.dart';
import '../theme/app_theme.dart';
import '../widgets/common_widgets.dart';

const int _kMaxBufferLen = 40;

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  final MqttService _mqtt = MqttService.instance;

  MonitoringData _data = const MonitoringData();
  StreamSubscription<MonitoringData>? _dataSub;
  StreamSubscription<PumpStatus>? _tandonSub;
  StreamSubscription<PumpStatus>? _pembersihSub;
  StreamSubscription<PumpStatus>? _penyiramanSub;
  StreamSubscription<PumpStatus>? _lampuSub;

  // ==== Buffer realtime untuk grafik (diisi tiap ada data MQTT baru) ====
  final Map<String, List<double>> _buffers = {
    'Tegangan Turbine': [],
    'Arus Turbine': [],
    'Power Turbine': [],
    'Tegangan Panel': [],
    'Arus Panel': [],
    'Power Panel': [],
    'Tegangan Baterai': [],
    'Arus Keluar (Load)': [],
    'Power Keluar (Beban)': [],
  };

  final Map<String, double> _maxY = {
    'Tegangan Turbine': 40,
    'Arus Turbine': 10,
    'Power Turbine': 200,
    'Tegangan Panel': 30,
    'Arus Panel': 8,
    'Power Panel': 150,
    'Tegangan Baterai': 30,
    'Arus Keluar (Load)': 10,
    'Power Keluar (Beban)': 250,
  };

  String _selectedMetric = 'Tegangan Turbine';

  // ==== Status kontrol pompa ====
  bool _tandonOn = false;
  String _tandonMode = PompaMode.tandonManual;
  String? _tandonWarning;

  bool _pembersihOn = false;
  String _pembersihMode = PompaMode.pembersihManual;
  String? _pembersihWarning;

  bool _penyiramanOn = false;
  String _penyiramanMode = PompaMode.penyiramanManual;
  String? _penyiramanWarning;

  bool _lampuOn = false;
  String _lampuMode = PompaMode.lampuManual;
  String? _lampuWarning;

  @override
  void initState() {
    super.initState();
    _dataSub = _mqtt.dataStream.listen(_onData);
    _tandonSub = _mqtt.tandonStatusStream.listen((s) => _onStatus('tandon', s));
    _pembersihSub = _mqtt.pembersihStatusStream.listen((s) => _onStatus('pembersih', s));
    _penyiramanSub = _mqtt.penyiramanStatusStream.listen((s) => _onStatus('penyiraman', s));
    _lampuSub = _mqtt.lampuStatusStream.listen((s) => _onStatus('lampu', s));
  }

  @override
  void dispose() {
    _dataSub?.cancel();
    _tandonSub?.cancel();
    _pembersihSub?.cancel();
    _penyiramanSub?.cancel();
    _lampuSub?.cancel();
    super.dispose();
  }

  void _onData(MonitoringData data) {
    if (!mounted) return;
    setState(() {
      _data = data;
      _pushBuffer('Tegangan Turbine', data.vTurbin);
      _pushBuffer('Arus Turbine', data.iTurbin);
      _pushBuffer('Power Turbine', data.pTurbin);
      _pushBuffer('Tegangan Panel', data.vPanel);
      _pushBuffer('Arus Panel', data.iPanel);
      _pushBuffer('Power Panel', data.pPanel);
      _pushBuffer('Tegangan Baterai', data.vBattery);
      _pushBuffer('Arus Keluar (Load)', data.iLoad);
      _pushBuffer('Power Keluar (Beban)', data.pLoad);
    });
  }

  void _pushBuffer(String key, double value) {
    final list = _buffers[key]!;
    list.add(value);
    if (list.length > _kMaxBufferLen) list.removeAt(0);
  }

  void _onStatus(String pump, PumpStatus status) {
    if (!mounted) return;
    setState(() {
      switch (pump) {
        case 'tandon':
          _tandonOn = status.isOn;
          _tandonWarning = status.ditolak ? status.reasonText : null;
          break;
        case 'pembersih':
          _pembersihOn = status.isOn;
          _pembersihWarning = status.ditolak ? status.reasonText : null;
          break;
        case 'penyiraman':
          _penyiramanOn = status.isOn;
          _penyiramanWarning = status.ditolak ? status.reasonText : null;
          break;
        case 'lampu':
          _lampuOn = status.isOn;
          _lampuWarning = status.ditolak ? status.reasonText : null;
          break;
      }
    });
    if (status.ditolak) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Perintah ditolak: ${status.reasonText}')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        // ================= TURBINE =================
        SectionCard(
          title: 'TURBINE',
          icon: Icons.settings_input_component,
          child: Row(
            children: [
              Expanded(
                  child: StatValue(
                      label: 'Tegangan', value: '${_data.vTurbin.toStringAsFixed(1)} V')),
              Expanded(
                  child: StatValue(
                      label: 'Arus', value: '${_data.iTurbin.toStringAsFixed(2)} A')),
              Expanded(
                  child: StatValue(
                      label: 'Daya',
                      value: '${_data.pTurbin.toStringAsFixed(0)} W',
                      emphasize: true)),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // ================= SOLAR PANEL =================
        SectionCard(
          title: 'SOLAR PANEL',
          icon: Icons.solar_power_outlined,
          child: Row(
            children: [
              Expanded(
                  child: StatValue(
                      label: 'Tegangan', value: '${_data.vPanel.toStringAsFixed(1)} V')),
              Expanded(
                  child: StatValue(
                      label: 'Arus', value: '${_data.iPanel.toStringAsFixed(2)} A')),
              Expanded(
                  child: StatValue(
                      label: 'Daya',
                      value: '${_data.pPanel.toStringAsFixed(0)} W',
                      emphasize: true)),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // ================= BATERAI =================
        SectionCard(
          title: 'BATERAI',
          icon: Icons.battery_charging_full,
          child: Builder(builder: (context) {
            final c = AppColors.of(context);
            return Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: StatValue(
                      label: 'Tegangan', value: '${_data.vBattery.toStringAsFixed(1)} V'),
                ),
                Column(
                  children: [
                    Text('Persentase', style: TextStyle(color: c.textSecondary, fontSize: 11.5)),
                    const SizedBox(height: 6),
                    CircularPercent(
                      percent: _data.batteryPercent.toDouble(),
                      size: 82,
                      centerText: '${_data.batteryPercent}%',
                    ),
                  ],
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text('Status', style: TextStyle(color: c.textSecondary, fontSize: 11.5)),
                      const SizedBox(height: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: c.accentSoft,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          _data.batteryStatus,
                          style: TextStyle(
                              color: c.accent, fontWeight: FontWeight.bold, fontSize: 12),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            );
          }),
        ),
        const SizedBox(height: 12),

        // ================= LOAD =================
        SectionCard(
          title: 'LOAD',
          icon: Icons.bolt,
          child: Row(
            children: [
              Expanded(
                  child: StatValue(
                      label: 'Arus Keluar', value: '${_data.iLoad.toStringAsFixed(2)} A')),
              Expanded(
                  child: StatValue(
                      label: 'Power Keluar (Beban)',
                      value: '${_data.pLoad.toStringAsFixed(0)} W',
                      emphasize: true)),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // ================= TANDON AIR =================
        SectionCard(
          title: 'TANDON AIR',
          icon: Icons.water_drop_outlined,
          child: Builder(builder: (context) {
            final c = AppColors.of(context);
            return Center(
              child: CircularPercent(
                percent: _data.waterLevel,
                size: 96,
                centerText: '${_data.waterLevel.toStringAsFixed(0)}%',
                bottomLabel:
                    Text('Kapasitas Air', style: TextStyle(color: c.textSecondary, fontSize: 12)),
              ),
            );
          }),
        ),
        const SizedBox(height: 12),

        // ================= KONTROL: POMPA PENGISI TANDON =================
        PumpControlCard(
          title: 'Pompa Pengisi Tandon',
          icon: Icons.water_drop,
          isOn: _tandonOn,
          manualEnabled: _tandonMode == PompaMode.tandonManual,
          onToggle: (v) {
            setState(() => _tandonOn = v);
            _mqtt.setTandon(v);
          },
          modeOptions: const [
            ModeOption(PompaMode.tandonJadwal, 'Jadwal'),
            ModeOption(PompaMode.tandonAuto, 'Auto'),
            ModeOption(PompaMode.tandonManual, 'Manual'),
          ],
          selectedMode: _tandonMode,
          onModeChanged: (m) {
            setState(() => _tandonMode = m);
            _mqtt.setTandonMode(m);
          },
          warningText: _tandonWarning,
        ),
        const SizedBox(height: 12),

        // ================= KONTROL: PEMBERSIH PANEL =================
        PumpControlCard(
          title: 'Pembersih Panel',
          icon: Icons.cleaning_services,
          isOn: _pembersihOn,
          manualEnabled: _pembersihMode == PompaMode.pembersihManual,
          onToggle: (v) {
            setState(() => _pembersihOn = v);
            _mqtt.setPembersih(v);
          },
          modeOptions: const [
            ModeOption(PompaMode.pembersihManual, 'Manual'),
            ModeOption(PompaMode.pembersihJadwal, 'Jadwal'),
          ],
          selectedMode: _pembersihMode,
          onModeChanged: (m) {
            setState(() => _pembersihMode = m);
            _mqtt.setPembersihMode(m);
          },
          warningText: _pembersihWarning,
        ),
        const SizedBox(height: 12),

        // ================= KONTROL: POMPA DISTRIBUSI PENYIRAMAN =================
        PumpControlCard(
          title: 'Pompa Distribusi Penyiraman',
          icon: Icons.grass,
          isOn: _penyiramanOn,
          manualEnabled: _penyiramanMode == PompaMode.penyiramanManual,
          onToggle: (v) {
            setState(() => _penyiramanOn = v);
            _mqtt.setPenyiraman(v);
          },
          modeOptions: const [
            ModeOption(PompaMode.penyiramanManual, 'Manual'),
            ModeOption(PompaMode.penyiramanJadwal, 'Jadwal'),
          ],
          selectedMode: _penyiramanMode,
          onModeChanged: (m) {
            setState(() => _penyiramanMode = m);
            _mqtt.setPenyiramanMode(m);
          },
          warningText: _penyiramanWarning,
        ),
        const SizedBox(height: 12),

        // ================= KONTROL: LAMPU PENERANGAN =================
        PumpControlCard(
          title: 'Lampu Penerangan 12V',
          icon: Icons.lightbulb_outline,
          isOn: _lampuOn,
          manualEnabled: _lampuMode == PompaMode.lampuManual,
          onToggle: (v) {
            setState(() => _lampuOn = v);
            _mqtt.setLampu(v);
          },
          modeOptions: const [
            ModeOption(PompaMode.lampuManual, 'Manual'),
            ModeOption(PompaMode.lampuJadwal, 'Jadwal'),
          ],
          selectedMode: _lampuMode,
          onModeChanged: (m) {
            setState(() => _lampuMode = m);
            _mqtt.setLampuMode(m);
          },
          warningText: _lampuWarning,
        ),
        const SizedBox(height: 12),

        // ================= GRAFIK MONITORING =================
        SectionCard(
          title: 'GRAFIK MONITORING',
          icon: Icons.show_chart,
          trailing: Builder(builder: (context) {
            final c = AppColors.of(context);
            return Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: c.surfaceAlt,
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: c.border),
              ),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<String>(
                  value: _selectedMetric,
                  dropdownColor: c.surface,
                  isDense: true,
                  style: TextStyle(color: c.textPrimary, fontSize: 12),
                  items: _buffers.keys
                      .map((m) => DropdownMenuItem(value: m, child: Text(m)))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setState(() => _selectedMetric = v);
                  },
                ),
              ),
            );
          }),
          child: Column(
            children: [
              SimpleLineChart(
                values: _buffers[_selectedMetric]!,
                maxY: _maxY[_selectedMetric]!,
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: _buffers.keys.map((m) {
                  return SizedBox(
                    width: (MediaQuery.of(context).size.width - 12 * 2 - 16 * 2 - 16) / 3,
                    child: MetricChip(
                      label: m,
                      selected: _selectedMetric == m,
                      onTap: () => setState(() => _selectedMetric = m),
                    ),
                  );
                }).toList(),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
      ],
    );
  }
}