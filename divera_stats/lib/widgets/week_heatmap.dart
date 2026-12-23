import 'package:flutter/material.dart';

import '../logic/alarm_statistics.dart';
import '../ui/colors.dart';

/// Einsätze nach Wochentag (Zeilen) und Zwei-Stunden-Block (Spalten).
///
/// Die Anzahl steht in jedem Feld, die Farbe hilft nur beim Überblick.
class WeekHeatmap extends StatelessWidget {
  static const int blockHours = 2;
  static const _weekdays = ['Mo', 'Di', 'Mi', 'Do', 'Fr', 'Sa', 'So'];

  final AlarmStatistics stats;

  const WeekHeatmap({super.key, required this.stats});

  @override
  Widget build(BuildContext context) {
    final counts = stats.countByWeekdayAndTime(blockHours: blockHours);
    final scheme = Theme.of(context).colorScheme;
    final muted = TextStyle(fontSize: 11, color: scheme.onSurfaceVariant);

    var max = 0;
    var peaks = 0;
    var peakDay = 0;
    var peakBlock = 0;
    for (var d = 0; d < counts.length; d++) {
      for (var b = 0; b < counts[d].length; b++) {
        if (counts[d][b] > max) {
          max = counts[d][b];
          peaks = 1;
          peakDay = d;
          peakBlock = b;
        } else if (counts[d][b] == max) {
          peaks++;
        }
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Nur bei einem eindeutigen Schwerpunkt, sonst wäre die Aussage zufällig
        if (max > 1 && peaks == 1)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              'Am häufigsten: ${_weekdays[peakDay]}, ${_range(peakBlock)} ($max Einsätze)',
              style: const TextStyle(fontSize: 13),
            ),
          ),
        Row(
          children: [
            const SizedBox(width: 26),
            for (var b = 0; b < 24 ~/ blockHours; b++)
              Expanded(
                child: Text(
                  b.isEven ? '${b * blockHours}h' : '',
                  style: muted,
                  softWrap: false,
                  overflow: TextOverflow.visible,
                ),
              ),
          ],
        ),
        const SizedBox(height: 4),
        for (var d = 0; d < counts.length; d++)
          Row(
            children: [
              SizedBox(width: 26, child: Text(_weekdays[d], style: muted)),
              for (var b = 0; b < counts[d].length; b++)
                Expanded(child: _cell(context, counts[d][b], max, '${_weekdays[d]}, ${_range(b)}')),
            ],
          ),
      ],
    );
  }

  static String _range(int block) => '${block * blockHours}–${(block + 1) * blockHours} Uhr';

  Widget _cell(BuildContext context, int count, int max, String slot) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final low = dark ? const Color(0xFF5A2323) : Colors.red.shade100;
    final high = dark ? Colors.red.shade300 : Colors.red.shade900;
    final color = count == 0
        ? Theme.of(context).colorScheme.surfaceContainerHighest.withValues(alpha: 0.5)
        : Color.lerp(low, high, max <= 1 ? 0 : (count - 1) / (max - 1))!;
    return Tooltip(
      message: '$slot: $count',
      triggerMode: TooltipTriggerMode.tap,
      child: Container(
        height: 26,
        margin: const EdgeInsets.all(1),
        alignment: Alignment.center,
        decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(3)),
        child: count == 0
            ? null
            : FittedBox(
                child: Text('$count', style: TextStyle(fontSize: 11, color: readableTextColor(color))),
              ),
      ),
    );
  }
}
