import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../ui/colors.dart';
import '../ui/theme.dart';

/// Ein Segment eines Kreisdiagramms.
class PieEntry {
  final String label;
  final int count;
  final Color color;

  const PieEntry(this.label, this.count, this.color);
}

/// Kreisdiagramm mit Legende rechts daneben.
class PieWithLegend extends StatelessWidget {
  final List<PieEntry> entries;
  final String emptyText;

  const PieWithLegend({super.key, required this.entries, this.emptyText = 'Keine Daten'});

  @override
  Widget build(BuildContext context) {
    if (entries.isEmpty) return Center(child: Text(emptyText));
    return Row(
      children: [
        Expanded(
          flex: 5,
          child: SizedBox(
            height: 190,
            child: PieChart(
              PieChartData(
                sectionsSpace: 2,
                centerSpaceRadius: 35,
                sections: [
                  for (final e in entries)
                    PieChartSectionData(
                      color: e.color,
                      value: e.count.toDouble(),
                      title: '${e.count}',
                      radius: 50,
                      titleStyle: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: readableTextColor(e.color),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          flex: 4,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final e in entries)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Row(
                    children: [
                      Container(
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(color: e.color, shape: BoxShape.circle),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          '${e.label} (${e.count})',
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Obergrenze und Schrittweite der y-Achse. Die Obergrenze liegt immer auf einem
/// Schritt, damit die oberste Zahl nicht mit der darunter zusammenstößt.
class AxisScale {
  final double max;
  final double interval;

  const AxisScale(this.max, this.interval);

  factory AxisScale.of(int maxValue) {
    final top = math.max(maxValue, 4);
    final step = (top / 5).ceil();
    return AxisScale((top / step).ceil() * step.toDouble(), step.toDouble());
  }
}

/// Einfaches Balkendiagramm über eine Liste von Werten.
class CountBarChart extends StatelessWidget {
  final List<int> values;

  /// Ohne Angabe die gemeinsame Diagrammfarbe, siehe [chartColor].
  final Color? color;

  /// Größte Balkenbreite. Bei vielen Werten werden die Balken schmaler.
  final double barWidth;

  /// Platzbedarf einer Beschriftung. Reicht der Platz nicht für alle, wird
  /// vom letzten Wert aus nur jede zweite, dritte … gezeigt.
  final double? labelWidth;

  /// Fester Höchstwert der y-Achse, z. B. 100 für Prozentwerte.
  final double? maxY;

  /// Beschriftung der x-Achse; `null` blendet die Beschriftung für den Index aus.
  final String? Function(int index) bottomLabel;
  final String Function(int index, int value)? tooltip;
  final void Function(int index)? onBarTap;

  const CountBarChart({
    super.key,
    required this.values,
    required this.bottomLabel,
    this.color,
    this.labelWidth,
    this.barWidth = 12,
    this.maxY,
    this.tooltip,
    this.onBarTap,
  });

  @override
  Widget build(BuildContext context) {
    final maxValue = values.isEmpty ? 0 : values.reduce(math.max);
    final axis = AxisScale.of(maxValue);
    final maxY = this.maxY ?? axis.max;
    final interval = this.maxY == null ? axis.interval : this.maxY! / 5;

    return LayoutBuilder(builder: (context, constraints) {
      final slot = math.max(1.0, (constraints.maxWidth - 28) / math.max(1, values.length));
      final labelSpace = labelWidth == null ? 0.0 : MediaQuery.textScalerOf(context).scale(labelWidth!);
      final labelStep = math.max(1, (labelSpace / slot).ceil());
      return _chart(context, maxY, interval, math.min(barWidth, slot * 0.65), labelStep);
    });
  }

  Widget _chart(BuildContext context, double maxY, double interval, double width, int labelStep) {
    final barColor = color ?? chartColor(context);
    return BarChart(
      BarChartData(
        alignment: BarChartAlignment.spaceAround,
        maxY: maxY,
        barTouchData: BarTouchData(
          enabled: true,
          // Auch über einem niedrigen Balken lässt sich tippen
          allowTouchBarBackDraw: true,
          touchTooltipData: BarTouchTooltipData(
            fitInsideHorizontally: true,
            fitInsideVertically: true,
            getTooltipItem: (group, groupIndex, rod, rodIndex) => BarTooltipItem(
              tooltip?.call(group.x, rod.toY.toInt()) ?? '${rod.toY.toInt()}',
              const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 11),
            ),
          ),
          touchCallback: onBarTap == null
              ? null
              : (event, response) {
                  final index = response?.spot?.touchedBarGroupIndex;
                  if (event is FlTapUpEvent && index != null && index >= 0 && index < values.length) {
                    onBarTap!(index);
                  }
                },
        ),
        titlesData: FlTitlesData(
          topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              interval: interval,
              reservedSize: 28,
              getTitlesWidget: (val, meta) => Text(val.toInt().toString(), style: const TextStyle(fontSize: 10)),
            ),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              getTitlesWidget: (val, meta) {
                final i = val.toInt();
                final label =
                    (i >= 0 && i < values.length && (values.length - 1 - i) % labelStep == 0) ? bottomLabel(i) : null;
                if (label == null) return const SizedBox.shrink();
                return Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(label, style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold)),
                );
              },
            ),
          ),
        ),
        gridData: FlGridData(show: true, horizontalInterval: interval, drawVerticalLine: false),
        borderData: FlBorderData(show: false),
        barGroups: [
          for (var i = 0; i < values.length; i++)
            BarChartGroupData(
              x: i,
              barRods: [
                BarChartRodData(
                  toY: values[i].toDouble(),
                  color: barColor,
                  width: width,
                  borderRadius: BorderRadius.circular(3),
                ),
              ],
            ),
        ],
      ),
    );
  }
}
