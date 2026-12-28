import 'package:flutter/material.dart';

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
import '../ui/format.dart';
import '../ui/theme.dart';
import '../widgets/charts.dart';
import '../widgets/week_heatmap.dart';
import '../widgets/year_overview.dart';

/// Statistik in drei Reitern (Überblick, Beteiligung, Zeiten) mit gemeinsamem
/// Filter, der beim Scrollen sichtbar bleibt.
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

  /// Neuer Filter. Die Tagesansicht schließt sich, weil ihr Monat außerhalb des
  /// neuen Zeitraums liegen kann.
  void _setFilter(AlarmFilter filter) => setState(() {
        _filter = filter;
        _drillDownMonth = null;
      });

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

    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Einsatzstatistik'),
          bottom: const TabBar(
            labelColor: Colors.white,
            unselectedLabelColor: Colors.white,
            indicatorColor: Colors.white,
            labelPadding: EdgeInsets.symmetric(horizontal: 4),
            tabs: [Tab(text: 'Überblick'), Tab(text: 'Beteiligung'), Tab(text: 'Zeiten')],
          ),
        ),
        body: Column(
          children: [
            _buildFilterBar(filtered.length),
            Expanded(
              child: TabBarView(
                children: [
                  _tab('overview', [
                    if (anyTime.isNotEmpty) ..._buildYearOverview(anyTime, now),
                    if (filtered.isEmpty)
                      _emptyHint()
                    else ...[
                      _section('Einsätze nach Stichwort', _buildKeywordPie(stats)),
                      _buildMonthSection(stats),
                    ],
                    if (widget.syncedSince != null && widget.alarms.isNotEmpty) _buildCoverageHint(widget.syncedSince!),
                  ]),
                  _tab('participation', [
                    if (filtered.isEmpty)
                      _emptyHint()
                    else ...[
                      _buildParticipation(now),
                      _section('Status-Verteilung', _buildStatusPie(stats)),
                    ],
                  ]),
                  _tab('times', [
                    if (filtered.isEmpty)
                      _emptyHint()
                    else ...[
                      _section('Einsätze nach Wochentag und Uhrzeit', WeekHeatmap(stats: stats)),
                      _section(
                        'Einsätze nach Wochentagen',
                        CountBarChart(
                          values: stats.countByWeekday(),
                          barWidth: 16,
                          bottomLabel: (i) => weekdayLabels[i],
                          tooltip: (i, v) => '${weekdayLabels[i]}\n${alarmCount(v)}',
                        ),
                        height: 220,
                      ),
                      _section(
                        'Einsätze nach Uhrzeit',
                        CountBarChart(
                          values: stats.countByHour(),
                          barWidth: 8,
                          bottomLabel: (i) => i % 3 == 0 ? '${i}h' : null,
                          tooltip: (i, v) => '$i–${i + 1} Uhr\n${alarmCount(v)}',
                        ),
                        height: 220,
                      ),
                    ],
                  ]),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _tab(String key, List<Widget> children) {
    return SingleChildScrollView(
      key: PageStorageKey(key),
      padding: const EdgeInsets.all(16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
    );
  }

  Widget _emptyHint() {
    return const Padding(
      padding: EdgeInsets.all(32),
      child: Text('Keine Einsätze für die gewählte Filterkombination vorhanden.', textAlign: TextAlign.center),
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
        Text('Kennzahlen und Jahresvergleich sind unabhängig vom gewählten Zeitraum.', style: hintStyle(context)),
      const SizedBox(height: 16),
      YearComparison(stats: yearStats),
      const SizedBox(height: 24),
    ];
  }

  Widget _section(String title, Widget child, {double? height}) {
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
    final oldest = widget.alarms.map((a) => a.date).reduce((a, b) => a.isBefore(b) ? a : b);
    return Padding(
      padding: const EdgeInsets.only(top: 24),
      child: Text(
        'Ältester gespeicherter Einsatz: ${formatDate(oldest)}. Die App ruft seit ${formatDate(since)} ab. '
        'DIVERA liefert nur nicht archivierte Einsätze, ältere können deshalb fehlen.',
        style: hintStyle(context),
      ),
    );
  }

  /// Eigene Beteiligung. Der Status-Filter bleibt hier außen vor: Er würde
  /// Zusagen oder Absagen aus der Grundmenge entfernen und die Quote verfälschen.
  Widget _buildParticipation(DateTime now) {
    final alarms = _filter.copyWith(excludedStatusIds: {}).apply(widget.alarms, now);
    final attending = _attendingStatusIds;
    final hasSelection = attending != null && attending.isNotEmpty;
    final muted = hintStyle(context);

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
        Text('Zugesagt bei ${overall.attended} von ${overall.total == 1 ? '1 Einsatz' : '${overall.total} Einsätzen'}'),
        if (_filter.excludedStatusIds.isNotEmpty) Text('Der Status-Filter wirkt hier nicht.', style: muted),
        const SizedBox(height: 12),
        Text('Zusagen je Monat in Prozent', style: muted),
        const SizedBox(height: 12),
        SizedBox(
          height: 180,
          child: CountBarChart(
            values: [for (final p in values) p.percent],
            maxY: 100,
            barWidth: 12,
            labelWidth: 40,
            bottomLabel: (i) => months[i].shortLabel,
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
    final byMonth = stats.countByMonth();
    final months = byMonth.keys.toList();
    final drill = _drillDownMonth;
    // Nach neu geladenen Daten kann der gewählte Monat fehlen
    final index = drill == null ? -1 : months.indexOf(drill);

    if (index < 0) {
      return _section(
        'Einsätze nach Monaten',
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Tippe auf einen Monat für die Tagesansicht.', style: hintStyle(context)),
            const SizedBox(height: 12),
            SizedBox(
              height: 220,
              child: CountBarChart(
                values: byMonth.values.toList(),
                barWidth: 16,
                labelWidth: 40,
                bottomLabel: (i) => months[i].shortLabel,
                tooltip: (i, v) => '${months[i].shortLabel}\n${alarmCount(v)}',
                onBarTap: (i) => setState(() => _drillDownMonth = months[i]),
              ),
            ),
          ],
        ),
      );
    }

    final month = months[index];
    final days = stats.countByDayOfMonth(month);
    IconButton step(IconData icon, String tooltip, int to) => IconButton(
          icon: Icon(icon),
          tooltip: tooltip,
          onPressed: to < 0 || to >= months.length ? null : () => setState(() => _drillDownMonth = months[to]),
        );
    return _section(
      'Einsätze im Monat ${month.shortLabel}',
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              TextButton.icon(
                onPressed: () => setState(() => _drillDownMonth = null),
                icon: const Icon(Icons.arrow_back),
                label: const Text('Alle Monate'),
              ),
              const Spacer(),
              step(Icons.chevron_left, 'Vorheriger Monat', index - 1),
              step(Icons.chevron_right, 'Nächster Monat', index + 1),
            ],
          ),
          SizedBox(
            height: 220,
            child: CountBarChart(
              values: days,
              barWidth: 8,
              bottomLabel: (i) => (i == 0 || (i + 1) % 5 == 0) ? '${i + 1}.' : null,
              tooltip: (i, v) => '${formatDate(DateTime(month.year, month.month, i + 1))}\n${alarmCount(v)}',
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterBar(int count) {
    final scheme = Theme.of(context).colorScheme;
    final summary = _filterSummary(_statusIds.length);
    return Material(
      color: scheme.surfaceContainerHigh,
      child: ListTile(
        leading: const Icon(Icons.filter_list),
        title: Text('${alarmCount(count)} ausgewertet', style: const TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Text(summary ?? 'Kein Filter aktiv, tippen zum Filtern'),
        trailing: summary == null
            ? const Icon(Icons.expand_more)
            : IconButton(
                icon: const Icon(Icons.close),
                tooltip: 'Filter zurücksetzen',
                onPressed: () => _setFilter(AlarmFilter(catalog: _filter.catalog)),
              ),
        onTap: _openFilterSheet,
      ),
    );
  }

  Future<void> _openFilterSheet() {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (context) => StatefulBuilder(
        builder: (context, setSheetState) => _buildFilterSheet((filter) {
          _setFilter(filter);
          setSheetState(() {});
        }),
      ),
    );
  }

  Widget _buildFilterSheet(ValueChanged<AlarmFilter> onChanged) {
    final units = AlarmFilter.availableUnits(widget.alarms);
    final keywords = AlarmFilter.availableKeywords(_unitAlarms, _filter.catalog);
    final selectedKeyword = keywords.contains(_filter.keyword) ? _filter.keyword : const KeywordSelection.all();
    final statusIds = _statusIds;
    final catalog = widget.statusCatalog;
    final count = _filter.apply(widget.alarms, widget.now ?? DateTime.now()).length;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (units.isNotEmpty) ...[
                  DropdownButtonFormField<String?>(
                    initialValue: _filter.unit,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Einheit', prefixIcon: Icon(Icons.groups, size: 20)),
                    items: [
                      const DropdownMenuItem(value: null, child: Text('Alle Einheiten')),
                      for (final u in units)
                        DropdownMenuItem(value: u, child: Text(_unitLabel(u), overflow: TextOverflow.ellipsis)),
                    ],
                    // Stichworte und Status sind je Einheit verschieden, daher zurücksetzen
                    onChanged: (u) =>
                        onChanged(AlarmFilter(timeframe: _filter.timeframe, unit: u, catalog: _filter.catalog)),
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
                    if (t != null) onChanged(_filter.copyWith(timeframe: t));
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
                    if (k != null) onChanged(_filter.copyWith(keyword: k));
                  },
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    const Expanded(child: Text('Status', style: TextStyle(fontWeight: FontWeight.bold))),
                    TextButton(
                      onPressed: () => onChanged(_filter.copyWith(excludedStatusIds: {})),
                      child: const Text('Alle'),
                    ),
                    TextButton(
                      onPressed: () => onChanged(_filter.copyWith(excludedStatusIds: statusIds.toSet())),
                      child: const Text('Keine'),
                    ),
                  ],
                ),
                for (final id in statusIds) _statusCheckbox(id, catalog.labelFor(id), catalog.colorFor(id), onChanged),
              ],
            ),
          ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: () => Navigator.pop(context),
                child: Text('${alarmCount(count)} anzeigen'),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _statusCheckbox(int statusId, String label, Color color, ValueChanged<AlarmFilter> onChanged) {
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
          Expanded(child: Text(label)),
        ],
      ),
      value: !_filter.excludedStatusIds.contains(statusId),
      dense: true,
      controlAffinity: ListTileControlAffinity.leading,
      contentPadding: EdgeInsets.zero,
      onChanged: (checked) {
        final excluded = {..._filter.excludedStatusIds};
        if (checked == true) {
          excluded.remove(statusId);
        } else {
          excluded.add(statusId);
        }
        onChanged(_filter.copyWith(excludedStatusIds: excluded));
      },
    );
  }

  /// Kurzfassung der aktiven Filter, `null` ohne Filter.
  String? _filterSummary(int totalStatuses) {
    final parts = <String>[
      if (_filter.unit != null) 'Einheit: ${_unitLabel(_filter.unit!)}',
      if (_filter.timeframe != Timeframe.all) _filter.timeframe.label,
      if (!_filter.keyword.isAll) 'Stichwort: ${_filter.keyword.label}',
      if (_filter.excludedStatusIds.isNotEmpty)
        'Status (${totalStatuses - _filter.excludedStatusIds.length}/$totalStatuses)',
    ];
    return parts.isEmpty ? null : parts.join(' • ');
  }
}
