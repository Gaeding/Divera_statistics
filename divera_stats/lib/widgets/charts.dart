import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../ui/colors.dart';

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
          flex: 3,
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
        Expanded(
          flex: 2,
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
                          style: const TextStyle(fontSize: 11),
                          overflow: TextOverflow.ellipsis,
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

/// Einfaches Balkendiagramm über eine Liste von Werten.
class CountBarChart extends StatelessWidget {
  final List<int> values;
  final Color color;
  final double barWidth;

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
    this.color = Colors.amber,
    this.barWidth = 12,
    this.maxY,
    this.tooltip,
    this.onBarTap,
  });

  @override
  Widget build(BuildContext context) {
    final maxValue = values.isEmpty ? 0 : values.reduce(math.max);
    final maxY = this.maxY ?? math.max(maxValue, 4).toDouble();
    final interval = math.max(1, (maxY / 5).ceil()).toDouble();

    return BarChart(
      BarChartData(
        alignment: BarChartAlignment.spaceAround,
        maxY: maxY,
        barTouchData: BarTouchData(
          enabled: true,
          touchTooltipData: BarTouchTooltipData(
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
                final label = (i >= 0 && i < values.length) ? bottomLabel(i) : null;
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
                  color: color,
                  width: barWidth,
                  borderRadius: BorderRadius.circular(3),
                ),
              ],
            ),
        ],
      ),
    );
  }
}
