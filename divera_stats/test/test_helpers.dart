import 'package:divera_stats/models/alarm_model.dart';

/// Erzeugt einen Test-Alarm mit sinnvollen Standardwerten.
Alarm alarm({
  int id = 1,
  String title = 'FEU 2',
  DateTime? date,
  int status = 0,
  String text = '',
  String address = '',
  String unit = '',
}) {
  return Alarm(
    id: id,
    title: title,
    text: text,
    date: date ?? DateTime(2026, 1, 1, 12),
    address: address,
    myStatusId: status,
    unit: unit,
  );
}
