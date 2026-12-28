import 'package:intl/intl.dart';

const List<String> weekdayLabels = ['Mo', 'Di', 'Mi', 'Do', 'Fr', 'Sa', 'So'];

String formatDate(DateTime d) => DateFormat('dd.MM.yyyy').format(d);

/// z. B. „Mo, 28.12.2026, 09:46 Uhr“
String formatDateTime(DateTime d) =>
    '${weekdayLabels[d.weekday - 1]}, ${formatDate(d)}, ${DateFormat('HH:mm').format(d)} Uhr';

String alarmCount(int n) => n == 1 ? '1 Einsatz' : '$n Einsätze';
