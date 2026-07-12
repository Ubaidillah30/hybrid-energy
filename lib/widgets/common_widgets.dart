import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

/// App bar global: logo custom + judul "HYBRID ENERGY" + status Online/Offline
/// (berdasarkan koneksi MQTT) + switch mode gelap/terang.
class GlobalTopBar extends StatelessWidget {
  final String title;
  final bool isOnline;
  final bool isDarkMode;
  final ValueChanged<bool> onThemeChanged;

  const GlobalTopBar({
    super.key,
    required this.title,
    required this.isOnline,
    required this.isDarkMode,
    required this.onThemeChanged,
  });

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    return Container(
      padding: EdgeInsets.only(
        top: MediaQuery.of(context).padding.top + 10,
        bottom: 14,
        left: 14,
        right: 14,
      ),
      decoration: BoxDecoration(
        color: c.surface,
        border: Border(bottom: BorderSide(color: c.border)),
      ),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: Image.asset(
              'assets/images/logo.png',
              width: 32,
              height: 32,
              fit: BoxFit.cover,
              errorBuilder: (context, error, stackTrace) => Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: c.accentSoft,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(Icons.bolt, color: c.accent, size: 18),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    color: c.textPrimary,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 0.3,
                  ),
                ),
                const SizedBox(height: 2),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(
                        color: isOnline ? c.success : c.danger,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 5),
                    Text(
                      isOnline ? 'Online' : 'Offline',
                      style: TextStyle(
                        color: c.textSecondary,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Icon(
            isDarkMode ? Icons.dark_mode_outlined : Icons.light_mode_outlined,
            color: c.textSecondary,
            size: 18,
          ),
          Transform.scale(
            scale: 0.75,
            child: Switch(
              value: isDarkMode,
              onChanged: onThemeChanged,
              activeColor: c.accent,
              inactiveThumbColor: c.textSecondary,
              inactiveTrackColor: c.surfaceAlt,
            ),
          ),
        ],
      ),
    );
  }
}

/// Kartu section modern: ikon dalam badge bulat (warna aksen tunggal),
/// judul netral, tanpa variasi warna per-section.
class SectionCard extends StatelessWidget {
  final String title;
  final IconData? icon;
  final Widget child;
  final Widget? trailing;

  const SectionCard({
    super.key,
    required this.title,
    required this.child,
    this.icon,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: c.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (icon != null) ...[
                Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    color: c.accentSoft,
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: Icon(icon, size: 16, color: c.accent),
                ),
                const SizedBox(width: 10),
              ],
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    color: c.textPrimary,
                    fontWeight: FontWeight.w700,
                    fontSize: 13.5,
                    letterSpacing: 0.2,
                  ),
                ),
              ),
              if (trailing != null) trailing!,
            ],
          ),
          const SizedBox(height: 14),
          child,
        ],
      ),
    );
  }
}

/// Satu kolom statistik: label kecil di atas, value besar netral di bawah.
class StatValue extends StatelessWidget {
  final String label;
  final String value;
  final bool emphasize;

  const StatValue({
    super.key,
    required this.label,
    required this.value,
    this.emphasize = false,
  });

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: TextStyle(color: c.textSecondary, fontSize: 11.5)),
        const SizedBox(height: 4),
        Text(
          value,
          style: TextStyle(
            color: emphasize ? c.accent : c.textPrimary,
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    );
  }
}

/// Ring / donut chart untuk persentase (baterai, tandon air, dll).
class CircularPercent extends StatelessWidget {
  final double percent;
  final Color? color;
  final double size;
  final String centerText;
  final Widget? bottomLabel;

  const CircularPercent({
    super.key,
    required this.percent,
    this.color,
    this.size = 100,
    required this.centerText,
    this.bottomLabel,
  });

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final ringColor = color ?? c.accent;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: size,
          height: size,
          child: CustomPaint(
            painter: _RingPainter(percent: percent, color: ringColor, trackColor: c.surfaceAlt),
            child: Center(
              child: Text(
                centerText,
                style: TextStyle(
                  color: c.textPrimary,
                  fontWeight: FontWeight.bold,
                  fontSize: size * 0.2,
                ),
              ),
            ),
          ),
        ),
        if (bottomLabel != null) ...[
          const SizedBox(height: 6),
          bottomLabel!,
        ],
      ],
    );
  }
}

class _RingPainter extends CustomPainter {
  final double percent;
  final Color color;
  final Color trackColor;

  _RingPainter({required this.percent, required this.color, required this.trackColor});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.width - 12) / 2;
    final strokeWidth = size.width * 0.1;

    final bgPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    final fgPaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    canvas.drawCircle(center, radius, bgPaint);

    final sweep = 2 * math.pi * (percent / 100).clamp(0, 1);
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -math.pi / 2,
      sweep,
      false,
      fgPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _RingPainter oldDelegate) =>
      oldDelegate.percent != percent || oldDelegate.color != color;
}

/// Chip kecil untuk memilih metrik grafik.
class MetricChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const MetricChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? c.accentSoft : c.surfaceAlt,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: selected ? c.accent : c.border),
        ),
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: TextStyle(
            color: selected ? c.accent : c.textSecondary,
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}

/// Line chart sederhana (rolling buffer realtime) berbasis CustomPainter.
class SimpleLineChart extends StatelessWidget {
  final List<double> values;
  final double maxY;

  const SimpleLineChart({super.key, required this.values, required this.maxY});

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    return SizedBox(
      height: 170,
      width: double.infinity,
      child: CustomPaint(
        painter: _LineChartPainter(
          values: values,
          color: c.accent,
          maxY: maxY,
          gridColor: c.border,
          labelColor: c.textSecondary,
        ),
      ),
    );
  }
}

class _LineChartPainter extends CustomPainter {
  final List<double> values;
  final Color color;
  final double maxY;
  final Color gridColor;
  final Color labelColor;

  _LineChartPainter({
    required this.values,
    required this.color,
    required this.maxY,
    required this.gridColor,
    required this.labelColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    const leftPad = 30.0;
    const bottomPad = 4.0;
    final chartW = size.width - leftPad;
    final chartH = size.height - bottomPad;
    final safeMaxY = maxY <= 0 ? 1.0 : maxY;

    final gridPaint = Paint()
      ..color = gridColor
      ..strokeWidth = 1;

    final textStyle = TextStyle(color: labelColor, fontSize: 9);
    for (int i = 0; i <= 4; i++) {
      final y = chartH - (chartH / 4) * i;
      canvas.drawLine(Offset(leftPad, y), Offset(size.width, y), gridPaint);
      final label = (safeMaxY / 4 * i).toStringAsFixed(0);
      final tp = TextPainter(
        text: TextSpan(text: label, style: textStyle),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(0, y - tp.height / 2));
    }

    if (values.length < 2) {
      final tp = TextPainter(
        text: TextSpan(text: 'Menunggu data...', style: textStyle),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(leftPad + 8, chartH / 2 - tp.height / 2));
      return;
    }

    final path = Path();
    final stepX = chartW / (values.length - 1);
    for (int i = 0; i < values.length; i++) {
      final x = leftPad + stepX * i;
      final y = chartH - (values[i] / safeMaxY).clamp(0, 1) * chartH;
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }

    final linePaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(path, linePaint);

    final fillPath = Path.from(path)
      ..lineTo(leftPad + chartW, chartH)
      ..lineTo(leftPad, chartH)
      ..close();
    canvas.drawPath(fillPath, Paint()..color = color.withOpacity(0.08));
  }

  @override
  bool shouldRepaint(covariant _LineChartPainter oldDelegate) => true;
}

/// Header baris tabel (Tanggal / Mulai / Selesai / Aksi dst).
class TableHeaderRow extends StatelessWidget {
  final List<String> columns;
  final List<int> flex;

  const TableHeaderRow({super.key, required this.columns, required this.flex});

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    return Row(
      children: List.generate(columns.length, (i) {
        return Expanded(
          flex: flex[i],
          child: Text(
            columns[i],
            style: TextStyle(color: c.textSecondary, fontSize: 11.5, fontWeight: FontWeight.w500),
          ),
        );
      }),
    );
  }
}

// =====================================================================
// ================= WIDGET KONTROL POMPA (BARU) ======================
// =====================================================================

class ModeOption {
  final String value;
  final String label;
  const ModeOption(this.value, this.label);
}

/// Segmented control untuk memilih mode (mis. Manual / Auto / Jadwal).
class ModeSegmented extends StatelessWidget {
  final List<ModeOption> options;
  final String selected;
  final ValueChanged<String> onChanged;

  const ModeSegmented({
    super.key,
    required this.options,
    required this.selected,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: c.surfaceAlt,
        borderRadius: BorderRadius.circular(9),
      ),
      child: Row(
        children: options.map((opt) {
          final isSelected = opt.value == selected;
          return Expanded(
            child: GestureDetector(
              onTap: () => onChanged(opt.value),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 150),
                padding: const EdgeInsets.symmetric(vertical: 8),
                decoration: BoxDecoration(
                  color: isSelected ? c.accent : Colors.transparent,
                  borderRadius: BorderRadius.circular(7),
                ),
                alignment: Alignment.center,
                child: Text(
                  opt.label,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: isSelected ? Colors.black : c.textSecondary,
                  ),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}

/// Kartu kontrol 1 pompa lengkap: ikon+judul, badge status ON/OFF,
/// pemilih mode, dan switch ON/OFF (otomatis nonaktif kalau mode
/// bukan manual, karena device yang mengendalikan sendiri).
class PumpControlCard extends StatelessWidget {
  final String title;
  final IconData icon;
  final bool isOn;
  final bool manualEnabled;
  final ValueChanged<bool> onToggle;
  final List<ModeOption> modeOptions;
  final String selectedMode;
  final ValueChanged<String> onModeChanged;
  final String? warningText;

  const PumpControlCard({
    super.key,
    required this.title,
    required this.icon,
    required this.isOn,
    required this.manualEnabled,
    required this.onToggle,
    required this.modeOptions,
    required this.selectedMode,
    required this.onModeChanged,
    this.warningText,
  });

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    return SectionCard(
      title: title,
      icon: icon,
      trailing: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
        decoration: BoxDecoration(
          color: isOn ? c.accentSoft : c.surfaceAlt,
          borderRadius: BorderRadius.circular(7),
        ),
        child: Text(
          isOn ? 'ON' : 'OFF',
          style: TextStyle(
            color: isOn ? c.success : c.textSecondary,
            fontSize: 11,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Mode', style: TextStyle(color: c.textSecondary, fontSize: 11.5)),
          const SizedBox(height: 6),
          ModeSegmented(options: modeOptions, selected: selectedMode, onChanged: onModeChanged),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: Text(
                  manualEnabled ? 'Kontrol manual' : 'Dikendalikan otomatis oleh device',
                  style: TextStyle(color: c.textSecondary, fontSize: 11.5),
                ),
              ),
              Transform.scale(
                scale: 0.85,
                child: Switch(
                  value: isOn,
                  onChanged: manualEnabled ? onToggle : null,
                  activeColor: c.accent,
                  inactiveThumbColor: c.textSecondary,
                  inactiveTrackColor: c.surfaceAlt,
                ),
              ),
            ],
          ),
          if (warningText != null) ...[
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: c.danger.withOpacity(0.12),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  Icon(Icons.error_outline, size: 14, color: c.danger),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      warningText!,
                      style: TextStyle(color: c.danger, fontSize: 11.5, fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}