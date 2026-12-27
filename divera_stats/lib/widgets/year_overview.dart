import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../logic/year_statistics.dart';

/// Vier Kennzahlen zum laufenden Jahr.
class KeyFigures extends StatelessWidget {
  final YearStatistics stats;

  const KeyFigures({super.key, required this.stats});

  @override
  Widget build(BuildContext context) {
    final average = stats.averagePerMonth;
    final days = stats.daysSinceLast;
    final busiest = stats.busiestDay;

    final tiles = [
      _KeyFigure(label: 'Einsätze ${stats.year}', value: '${stats.currentCount}'),
      _KeyFigure(
        label: 'Ø pro Monat ${stats.year}',
        value: average == null ? '–' : average.toStringAsFixed(1).replaceAll('.', ','),
      ),
      _KeyFigure(
        label: 'Letzter Einsatz',
        value: switch (days) {
          null => '–',
          0 => 'Heute',
          1 => 'Gestern',
          _ => 'Vor $days Tagen',
        },
      ),
      _KeyFigure(
        label: busiest == null ? 'Stärkster Tag ${stats.year}' : 'Stärkster Tag: ${_alarmCount(busiest.count)}',
        value: busiest == null ? '–' : DateFormat('dd.MM.yyyy').format(busiest.day),
      ),
    ];

    return Column(
      children: [
        for (var i = 0; i < tiles.length; i += 2)
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: tiles[i]),
                const SizedBox(width: 8),
                Expanded(child: tiles[i + 1]),
              ],
            ),
          ),
      ],
    );
  }

  static String _alarmCount(int n) => n == 1 ? '1 Einsatz' : '$n Einsätze';
}

class _KeyFigure extends StatelessWidget {
  final String label;
  final String value;

  const _KeyFigure({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant)),
            const SizedBox(height: 4),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(value, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      ),
    );
  }
}

/// Laufendes Jahr und Vorjahr Monat für Monat nebeneinander.
class YearComparison extends StatelessWidget {
  final YearStatistics stats;

  const YearComparison({super.key, required this.stats});

  static const _months = ['Jan', 'Feb', 'Mär', 'Apr', 'Mai', 'Jun', 'Jul', 'Aug', 'Sep', 'Okt', 'Nov', 'Dez'];

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final currentColor = dark ? Colors.red.shade400 : Colors.red.shade600;
    const previousColor = Color(0xFF78909C); // blueGrey 400, in hell und dunkel gut sichtbar
    final muted = TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Jahresvergleich ${stats.previousYear} / ${stats.year}',
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 4),
        if (stats.hasPreviousYear) ...[
          Text(_summary(), style: const TextStyle(fontSize: 13)),
          if (!stats.previousYearComplete)
            Text(
              'Der älteste gespeicherte Einsatz ist vom ${DateFormat('dd.MM.yyyy').format(stats.dataStart!)}. '
              'Der Vergleich ist deshalb unvollständig.',
              style: muted,
            ),
          const SizedBox(height: 8),
          Row(
            children: [
              _LegendItem(color: previousColor, label: '${stats.previousYear}'),
              const SizedBox(width: 16),
              _LegendItem(color: currentColor, label: '${stats.year}'),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(height: 220, child: _chart(previousColor, currentColor)),
        ] else
          Text(
            'Für ${stats.previousYear} sind keine Einsätze gespeichert. '
            'Der Vergleich erscheint, sobald Einsätze aus zwei Jahren vorliegen.',
            style: muted,
          ),
      ],
    );
  }

  String _summary() {
    final until = DateFormat('dd.MM.').format(stats.now);
    final change = stats.changePercent;
    final suffix = change == null ? '' : ' (${change > 0 ? '+' : ''}$change %)';
    return 'Jeweils bis $until: ${stats.currentCount} Einsätze, im Vorjahr ${stats.previousCountToDate}$suffix';
  }

  Widget _chart(Color previousColor, Color currentColor) {
    final previous = stats.monthlyCounts(stats.previousYear);
    final current = stats.monthlyCounts(stats.year);
    final maxY = math.max([...previous, ...current].reduce(math.max), 4).toDouble();
    final interval = math.max(1, (maxY / 5).ceil()).toDouble();

    BarChartRodData rod(int value, Color color) => BarChartRodData(
          toY: value.toDouble(),
          color: color,
          width: 8,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(3)),
        );

    return BarChart(
      BarChartData(
        alignment: BarChartAlignment.spaceAround,
        maxY: maxY,
        barTouchData: BarTouchData(
          touchTooltipData: BarTouchTooltipData(
            fitInsideHorizontally: true,
            fitInsideVertically: true,
            getTooltipItem: (group, groupIndex, rod, rodIndex) => BarTooltipItem(
              '${_months[group.x]}\n${stats.previousYear}: ${previous[group.x]}\n${stats.year}: ${current[group.x]}',
              const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 11),
            ),
          ),
        ),
        titlesData: FlTitlesData(
          topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              interval: interval,
              reservedSize: 28,
              getTitlesWidget: (val, meta) => Text('${val.toInt()}', style: const TextStyle(fontSize: 10)),
            ),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              getTitlesWidget: (val, meta) => Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(_months[val.toInt()], style: const TextStyle(fontSize: 10)),
              ),
            ),
          ),
        ),
        gridData: FlGridData(show: true, horizontalInterval: interval, drawVerticalLine: false),
        borderData: FlBorderData(show: false),
        barGroups: [
          for (var i = 0; i < 12; i++)
            BarChartGroupData(
              x: i,
              barsSpace: 2,
              barRods: [rod(previous[i], previousColor), rod(current[i], currentColor)],
            ),
        ],
      ),
    );
  }
}

class _LegendItem extends StatelessWidget {
  final Color color;
  final String label;

  const _LegendItem({required this.color, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(2)),
        ),
        const SizedBox(width: 6),
        Text(label, style: const TextStyle(fontSize: 12)),
      ],
    );
  }
}
