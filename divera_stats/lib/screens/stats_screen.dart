import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../logic/alarm_filter.dart';
import '../logic/alarm_statistics.dart';
import '../logic/participation.dart';
import '../logic/timeframe.dart';
import '../logic/year_statistics.dart';
import '../models/alarm_model.dart';
import '../models/status_definition.dart';
import '../services/keyword_catalog_store.dart';
import '../services/participation_store.dart';
import '../ui/colors.dart';
import '../widgets/charts.dart';
import '../widgets/week_heatmap.dart';
import '../widgets/year_overview.dart';

/// Statistik-Ansicht mit Filtern (Zeitraum, Stichwort, Status) und Diagrammen.
///
/// Die Berechnungen liegen in [AlarmFilter] und [AlarmStatistics]; dieser
/// Screen kümmert sich nur um Darstellung und Bedienung.
class StatsScreen extends StatefulWidget {
  final List<Alarm> alarms;
  final StatusCatalog statusCatalog;

  /// Zeitpunkt des ersten erfolgreichen Syncs, falls bekannt.
  final DateTime? syncedSince;

  /// Für Tests: fester „Jetzt“-Zeitpunkt.
  final DateTime? now;

  const StatsScreen({
    super.key,
    required this.alarms,
    this.statusCatalog = const StatusCatalog.empty(),
    this.syncedSince,
    this.now,
  });

  @override
  State<StatsScreen> createState() => _StatsScreenState();
}

class _StatsScreenState extends State<StatsScreen> {
  AlarmFilter _filter = const AlarmFilter();
  YearMonth? _drillDownMonth;

  /// Status, die als Zusage zählen; `null`, solange nichts festgelegt ist.
  Set<int>? _attendingStatusIds;

  @override
  void initState() {
    super.initState();
    _loadPreferences();
  }

  Future<void> _loadPreferences() async {
    final ids = await const ParticipationStore().read();
    final catalog = await const KeywordCatalogStore().read();
    if (!mounted) return;
    setState(() {
      _attendingStatusIds = ids;
      _filter = _filter.copyWith(catalog: catalog);
    });
  }

  static const _weekdays = ['Mo', 'Di', 'Mi', 'Do', 'Fr', 'Sa', 'So'];

  /// Einsätze der gewählten Einheit (ohne Auswahl: alle).
  List<Alarm> get _unitAlarms => AlarmFilter(unit: _filter.unit).apply(widget.alarms, widget.now ?? DateTime.now());

  List<int> get _statusIds {
    final inData = _unitAlarms.map((a) => a.myStatusId).toSet();
    final ids = widget.statusCatalog.orderedIds(inData);
    final unit = _filter.unit;
    if (unit == null) return ids;
    // Status anderer Einheiten ausblenden, wenn eine Einheit gewählt ist
    return ids
        .where((id) => id == Alarm.noResponseStatusId || inData.contains(id) || widget.statusCatalog[id]?.unit == unit)
        .toList();
  }

  static String _unitLabel(String unit) => unit.isEmpty ? 'Ohne Zuordnung' : unit;

  @override
  Widget build(BuildContext context) {
    final now = widget.now ?? DateTime.now();
    final filtered = _filter.apply(widget.alarms, now);
    final stats = AlarmStatistics(filtered, keywords: _filter.catalog);
    // Kennzahlen und Jahresvergleich haben ihren eigenen Zeitraum, folgen aber
    // dem Einheiten-, Stichwort- und Status-Filter.
    final anyTime = _filter.copyWith(timeframe: Timeframe.all).apply(widget.alarms, now);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Einsatzstatistik'),
        backgroundColor: Colors.redAccent,
        foregroundColor: Colors.white,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildFilterCard(filtered.length),
            if (widget.syncedSince != null) _buildCoverageHint(widget.syncedSince!),
            if (anyTime.isNotEmpty) ..._buildYearOverview(anyTime, now),
            if (filtered.isEmpty)
              const Center(
                child: Padding(
                  padding: EdgeInsets.all(32),
                  child: Text(
                    'Keine Einsätze für die gewählte Filterkombination vorhanden.',
                    textAlign: TextAlign.center,
                  ),
                ),
              )
            else ...[
              _buildParticipation(now),
              _section('Status-Verteilung', 200, _buildStatusPie(stats)),
              _section('Einsätze nach Stichwort', 200, _buildKeywordPie(stats)),
              _section(
                'Einsätze nach Wochentagen',
                220,
                CountBarChart(
                  values: stats.countByWeekday(),
                  color: Colors.orangeAccent,
                  barWidth: 16,
                  bottomLabel: (i) => _weekdays[i],
                ),
              ),
              _section(
                'Einsätze nach Uhrzeit (Stunden)',
                220,
                CountBarChart(
                  values: stats.countByHour(),
                  barWidth: 8,
                  bottomLabel: (i) => i % 3 == 0 ? '${i}h' : null,
                  tooltip: (i, v) => '$i–${i + 1} Uhr\n$v Einsätze',
                ),
              ),
              const Text(
                'Einsätze nach Wochentag und Uhrzeit',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 12),
              WeekHeatmap(stats: stats),
              const SizedBox(height: 24),
              _buildMonthSection(stats),
            ],
          ],
        ),
      ),
    );
  }

  List<Widget> _buildYearOverview(List<Alarm> alarms, DateTime now) {
    final dates = _unitAlarms.map((a) => a.date);
    final yearStats = YearStatistics(
      alarms,
      now: now,
      dataStart: dates.isEmpty ? null : dates.reduce((a, b) => a.isBefore(b) ? a : b),
    );
    return [
      KeyFigures(stats: yearStats),
      if (_filter.timeframe != Timeframe.all)
        const Text(
          'Kennzahlen und Jahresvergleich sind unabhängig vom gewählten Zeitraum.',
          style: TextStyle(fontSize: 12, color: Colors.grey),
        ),
      const SizedBox(height: 16),
      YearComparison(stats: yearStats),
      const SizedBox(height: 24),
    ];
  }

  Widget _section(String title, double height, Widget child) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          const SizedBox(height: 12),
          SizedBox(height: height, child: child),
        ],
      ),
    );
  }

  Widget _buildCoverageHint(DateTime since) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Row(
        children: [
          const Icon(Icons.info_outline, size: 16, color: Colors.grey),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              'DIVERA liefert nur nicht archivierte Einsätze. Die Statistik enthält, '
              'was die App seit ${DateFormat('dd.MM.yyyy').format(since)} synchronisiert hat.',
              style: const TextStyle(fontSize: 12, color: Colors.grey),
            ),
          ),
        ],
      ),
    );
  }

  /// Eigene Beteiligung. Der Status-Filter bleibt hier außen vor: Er würde
  /// Zusagen oder Absagen aus der Grundmenge entfernen und die Quote verfälschen.
  Widget _buildParticipation(DateTime now) {
    final alarms = _filter.copyWith(excludedStatusIds: {}).apply(widget.alarms, now);
    final attending = _attendingStatusIds;
    final hasSelection = attending != null && attending.isNotEmpty;
    final muted = TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant);

    final List<Widget> content;
    if (!hasSelection) {
      content = [
        const Text('Lege fest, welche Status als Zusage zählen. Dann zeigt die App, wie oft du dabei warst.'),
      ];
    } else {
      final overall = Participation.of(alarms, attending);
      final byMonth = Participation.byMonth(alarms, attending, last: 12);
      final months = byMonth.keys.toList();
      final values = byMonth.values.toList();
      content = [
        Text('${overall.percent} %', style: const TextStyle(fontSize: 28, fontWeight: FontWeight.bold)),
        Text('Zugesagt bei ${overall.attended} von ${overall.total} Einsätzen'),
        if (_filter.excludedStatusIds.isNotEmpty) Text('Der Status-Filter wirkt hier nicht.', style: muted),
        const SizedBox(height: 12),
        Text('Zusagen je Monat in Prozent', style: muted),
        const SizedBox(height: 12),
        SizedBox(
          height: 180,
          child: CountBarChart(
            values: [for (final p in values) p.percent],
            color: Colors.teal,
            maxY: 100,
            barWidth: 12,
            bottomLabel: (i) => months.length <= 7 || (months.length - 1 - i).isEven ? months[i].shortLabel : null,
            tooltip: (i, v) => '${months[i].shortLabel}: $v %\n${values[i].attended} von ${values[i].total}',
          ),
        ),
      ];
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text('Eigene Beteiligung', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              ),
              TextButton(onPressed: _editAttendingStatus, child: const Text('Status festlegen')),
            ],
          ),
          ...content,
        ],
      ),
    );
  }

  Future<void> _editAttendingStatus() async {
    final ids = _statusIds.where((id) => id != Alarm.noResponseStatusId).toList();
    final selected = {...?_attendingStatusIds};
    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Was zählt als Zusage?'),
          content: SizedBox(
            width: double.maxFinite,
            child: ids.isEmpty
                ? const Text('Es sind noch keine Status bekannt. Rufe zuerst deine Einsätze ab.')
                : ListView(
                    shrinkWrap: true,
                    children: [
                      for (final id in ids)
                        CheckboxListTile(
                          key: ValueKey('attending-$id'),
                          contentPadding: EdgeInsets.zero,
                          controlAffinity: ListTileControlAffinity.leading,
                          title: Text(widget.statusCatalog.labelFor(id)),
                          value: selected.contains(id),
                          onChanged: (checked) =>
                              setDialogState(() => checked == true ? selected.add(id) : selected.remove(id)),
                        ),
                    ],
                  ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Abbrechen')),
            TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Speichern')),
          ],
        ),
      ),
    );
    if (saved != true) return;
    await const ParticipationStore().write(selected);
    if (mounted) setState(() => _attendingStatusIds = selected);
  }

  Widget _buildStatusPie(AlarmStatistics stats) {
    final counts = stats.countByStatus();
    final catalog = widget.statusCatalog;
    return PieWithLegend(
      entries: [
        for (final id in _statusIds)
          if ((counts[id] ?? 0) > 0) PieEntry(catalog.labelFor(id), counts[id]!, catalog.colorFor(id)),
      ],
    );
  }

  Widget _buildKeywordPie(AlarmStatistics stats) {
    return PieWithLegend(
      emptyText: 'Keine Stichworte vorhanden',
      entries: [
        for (final e in stats.countByCategory().entries) PieEntry(e.key.label, e.value, keywordColor(e.key)),
      ],
    );
  }

  Widget _buildMonthSection(AlarmStatistics stats) {
    final drill = _drillDownMonth;
    final Widget chart;
    if (drill == null) {
      final byMonth = stats.countByMonth();
      final months = byMonth.keys.toList();
      chart = CountBarChart(
        values: byMonth.values.toList(),
        color: Colors.redAccent,
        barWidth: 16,
        bottomLabel: (i) => months[i].shortLabel,
        tooltip: (i, v) => '${months[i].shortLabel}\n$v Einsätze (Tippen für Tagesansicht)',
        onBarTap: (i) => setState(() => _drillDownMonth = months[i]),
      );
    } else {
      final days = stats.countByDayOfMonth(drill);
      chart = CountBarChart(
        values: days,
        barWidth: days.length > 28 ? 6 : 10,
        bottomLabel: (i) => (i == 0 || (i + 1) % 5 == 0) ? '${i + 1}.' : null,
        tooltip: (i, v) => '${i + 1}.${drill.shortLabel}\n$v Einsätze',
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                drill == null
                    ? 'Einsätze nach Monaten (Tippen für Tagesansicht)'
                    : 'Tagesansicht im Monat ${drill.shortLabel}',
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
            ),
            if (drill != null)
              TextButton(
                onPressed: () => setState(() => _drillDownMonth = null),
                child: const Text('Monate anzeigen', style: TextStyle(fontSize: 12)),
              ),
          ],
        ),
        const SizedBox(height: 12),
        SizedBox(height: 220, child: chart),
      ],
    );
  }

  Widget _buildFilterCard(int count) {
    final units = AlarmFilter.availableUnits(widget.alarms);
    final keywords = AlarmFilter.availableKeywords(_unitAlarms, _filter.catalog);
    final selectedKeyword = keywords.contains(_filter.keyword) ? _filter.keyword : const KeywordSelection.all();
    final statusIds = _statusIds;
    final catalog = widget.statusCatalog;

    return Card(
      elevation: 2,
      margin: const EdgeInsets.only(bottom: 16),
      clipBehavior: Clip.antiAlias,
      child: ExpansionTile(
        leading: const Icon(Icons.filter_list, color: Colors.redAccent),
        title: Text(
          'Filter anpassen ($count Einsätze)',
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
        ),
        subtitle: Text(_filterSummary(statusIds.length), style: const TextStyle(fontSize: 12, color: Colors.grey)),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Divider(),
                if (units.isNotEmpty) ...[
                  DropdownButtonFormField<String?>(
                    initialValue: _filter.unit,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Einheit',
                      prefixIcon: Icon(Icons.groups, size: 20),
                    ),
                    items: [
                      const DropdownMenuItem(value: null, child: Text('Alle Einheiten')),
                      for (final u in units)
                        DropdownMenuItem(value: u, child: Text(_unitLabel(u), overflow: TextOverflow.ellipsis)),
                    ],
                    // Stichworte und Status sind je Einheit verschieden, daher zurücksetzen
                    onChanged: (u) => setState(
                        () => _filter = AlarmFilter(timeframe: _filter.timeframe, unit: u, catalog: _filter.catalog)),
                  ),
                  const SizedBox(height: 12),
                ],
                DropdownButtonFormField<Timeframe>(
                  initialValue: _filter.timeframe,
                  decoration: const InputDecoration(
                    labelText: 'Zeitraum',
                    prefixIcon: Icon(Icons.calendar_today, size: 20),
                  ),
                  items: [
                    for (final t in Timeframe.values) DropdownMenuItem(value: t, child: Text(t.label)),
                  ],
                  onChanged: (t) {
                    if (t != null) setState(() => _filter = _filter.copyWith(timeframe: t));
                  },
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<KeywordSelection>(
                  key: ValueKey('keyword-${_filter.unit}'),
                  initialValue: selectedKeyword,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Stichwort',
                    prefixIcon: Icon(Icons.label_outline, size: 20),
                  ),
                  items: [
                    for (final k in keywords)
                      DropdownMenuItem(
                        value: k,
                        child: Text(
                          k.category != null ? 'Kategorie ${k.label}' : k.label,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                  onChanged: (k) {
                    if (k != null) setState(() => _filter = _filter.copyWith(keyword: k));
                  },
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    const Expanded(
                      child: Text('Status-Rückmeldungen:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                    ),
                    TextButton(
                      onPressed: () => setState(() => _filter = _filter.copyWith(excludedStatusIds: {})),
                      style: TextButton.styleFrom(padding: EdgeInsets.zero, minimumSize: const Size(40, 30)),
                      child: const Text('Alle', style: TextStyle(fontSize: 12)),
                    ),
                    const Text('•', style: TextStyle(color: Colors.grey)),
                    TextButton(
                      onPressed: () => setState(() => _filter = _filter.copyWith(excludedStatusIds: statusIds.toSet())),
                      style: TextButton.styleFrom(padding: EdgeInsets.zero, minimumSize: const Size(40, 30)),
                      child: const Text('Keine', style: TextStyle(fontSize: 12)),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Container(
                  decoration: BoxDecoration(
                    border: Border.all(color: Colors.grey.shade700),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Column(
                    children: [
                      for (final id in statusIds) _statusCheckbox(id, catalog.labelFor(id), catalog.colorFor(id)),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _statusCheckbox(int statusId, String label, Color color) {
    return CheckboxListTile(
      key: ValueKey('status-$statusId'),
      title: Row(
        children: [
          Container(
            width: 12,
            height: 12,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 8),
          Expanded(child: Text(label, style: const TextStyle(fontSize: 13))),
        ],
      ),
      value: !_filter.excludedStatusIds.contains(statusId),
      dense: true,
      controlAffinity: ListTileControlAffinity.leading,
      contentPadding: const EdgeInsets.symmetric(horizontal: 8),
      onChanged: (checked) {
        final excluded = {..._filter.excludedStatusIds};
        if (checked == true) {
          excluded.remove(statusId);
        } else {
          excluded.add(statusId);
        }
        setState(() => _filter = _filter.copyWith(excludedStatusIds: excluded));
      },
    );
  }

  String _filterSummary(int totalStatuses) {
    final parts = <String>[
      if (_filter.unit != null) 'Einheit: ${_unitLabel(_filter.unit!)}',
      if (_filter.timeframe != Timeframe.all) 'Zeit: ${_filter.timeframe.shortLabel}',
      if (!_filter.keyword.isAll) 'Stichwort: ${_filter.keyword.label}',
      if (_drillDownMonth != null) 'Monat: ${_drillDownMonth!.shortLabel}',
      if (_filter.excludedStatusIds.isNotEmpty)
        'Status (${totalStatuses - _filter.excludedStatusIds.length}/$totalStatuses)',
    ];
    return parts.isEmpty ? 'Alle Einsätze (keine Filter aktiv)' : parts.join(' • ');
  }
}
