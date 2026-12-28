import 'package:flutter/material.dart';

import '../domain/book.dart';
import '../domain/calendar.dart';
import '../domain/day.dart';
import '../domain/profile.dart';
import '../domain/rules.dart';
import 'common.dart';
import 'nudge_screen.dart';
import 'profile_form.dart';
import 'row_tile.dart';

class ClientsScreen extends StatelessWidget {
  const ClientsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = BookScope.of(context);
    final book = store.book;
    final today = store.today;
    final ids = book.clientIds.toList()
      ..sort(
        (a, b) => book
            .current(a)!
            .name
            .toLowerCase()
            .compareTo(book.current(b)!.name.toLowerCase()),
      );
    return Scaffold(
      appBar: AppBar(title: const Text('Clients')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => Navigator.push(
          context,
          MaterialPageRoute<void>(builder: (_) => const ProfileForm()),
        ),
        icon: const Icon(Icons.add),
        label: const Text('Add client'),
      ),
      body: ids.isEmpty
          ? const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'No clients yet. Add an Indian or a Philippine client; the '
                  'tool lists the filings its profile calls for.',
                ),
              ),
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 88),
              children: <Widget>[
                for (final id in ids) _ClientCard(id: id, today: today),
              ],
            ),
    );
  }
}

class _ClientCard extends StatelessWidget {
  const _ClientCard({required this.id, required this.today});
  final String id;
  final Day today;

  @override
  Widget build(BuildContext context) {
    final store = BookScope.of(context);
    final p = store.book.current(id)!;
    final rows = rowsFor(
      store.book,
      id,
      today,
      today.addDays(store.horizonDays),
    );
    final overdue = rows.where((r) => r.standing == Standing.overdue).length;
    final unset = rows.where((r) => r.standing == Standing.dateNotSet).length;
    final soon = rows
        .where(
          (r) =>
              r.standing == Standing.dueSoon || r.standing == Standing.dueToday,
        )
        .length;
    return Card(
      child: ListTile(
        title: Text(p.name),
        subtitle: Text(
          '${p.country.label}${p.active ? '' : ' · engagement ended'}\n'
          'Overdue $overdue · date not set $unset · due soon $soon',
        ),
        isThreeLine: true,
        trailing: const Icon(Icons.chevron_right),
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute<void>(builder: (_) => ClientScreen(clientId: id)),
        ),
      ),
    );
  }
}

class ClientScreen extends StatelessWidget {
  const ClientScreen({required this.clientId, super.key});
  final String clientId;

  @override
  Widget build(BuildContext context) {
    final store = BookScope.of(context);
    final book = store.book;
    final today = store.today;
    final p = book.current(clientId)!;
    final until = today.addDays(store.horizonDays);
    final cal = calendarFor(book, clientId, until);
    final rows = <DueRow>[
      for (final o in cal.occurrences) rowFor(book, o, today),
    ];
    final orphans = Board(
      book,
      today,
      store.horizonDays,
    ).orphanKeys.where((k) => splitKey(k)?.clientId == clientId).toList();
    final t = Theme.of(context).textTheme;
    final isCompany =
        p.country == Country.india && p.inEntity == InEntity.company;

    final children = <Widget>[
      Text(
        '${p.country.label} · calendar from '
        '${book.trackFrom(clientId)!.label}',
        style: t.bodyMedium,
      ),
      Text(_summary(p), style: t.bodySmall),
      const SizedBox(height: 8),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: <Widget>[
          FilledButton.icon(
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute<void>(
                builder: (_) => NudgeScreen(clientId: clientId),
              ),
            ),
            icon: const Icon(Icons.mail_outline),
            label: const Text('Request documents'),
          ),
          OutlinedButton(
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute<void>(
                builder: (_) => ProfileForm(clientId: clientId),
              ),
            ),
            child: const Text('Change profile'),
          ),
          if (isCompany)
            OutlinedButton(
              onPressed: () => _agm(context),
              child: const Text('Record an AGM date'),
            ),
        ],
      ),
      if (orphans.isNotEmpty) ...<Widget>[
        const SectionTitle('Recorded, but no longer in the calendar'),
        for (final k in orphans)
          for (final e in book.statusEventsFor(k))
            Card(
              child: ListTile(
                title: Text(
                  '${ruleById(splitKey(k)!.ruleId)?.title} · '
                  '${splitKey(k)!.slotKey}',
                ),
                subtitle: Text(_eventText(e)),
                trailing: TextButton(
                  onPressed: () => _voidEntry(context, e),
                  child: const Text('Void'),
                ),
              ),
            ),
      ],
      const SectionTitle('Calendar'),
      if (rows.isEmpty)
        const Text(
          'No dates from this profile in the period shown. Check the "not '
          'in this calendar" list below.',
        ),
      ..._byMonth(rows, t),
      const SectionTitle('Not in this calendar'),
      Text(
        'Filings this tool knows that the current profile leaves out:',
        style: t.bodySmall,
      ),
      for (final e in cal.excluded.entries)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: Text('• ${ruleById(e.key)!.title}: ${e.value}'),
        ),
      const SizedBox(height: 4),
      Text(
        'Not covered by this tool at all: Indian income-tax returns, GST for '
        'non-residents, event-based ROC forms, director KYC, SEC reports, '
        'and anything a city or State adds. Track those elsewhere.',
        style: t.bodySmall,
      ),
      const SectionTitle('Profile history'),
      for (final v in book.history(clientId))
        Text(
          '• From ${v.from.label}: ${_summary(v.profile)} '
          '(recorded ${Day.fromDateTime(v.at).label}'
          '${book.versions(clientId).contains(v) ? '' : ', replaced by a later '
                    'version for the same day'})',
          style: t.bodySmall,
        ),
    ];

    return Scaffold(
      appBar: AppBar(title: Text(p.name)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 24),
        children: children,
      ),
    );
  }

  List<Widget> _byMonth(List<DueRow> rows, TextTheme t) {
    final out = <Widget>[];
    String? month;
    for (final r in rows) {
      final d = r.o.sortDay;
      final m = '${monthNames[d.month - 1]} ${d.year}';
      if (m != month) {
        month = m;
        out.add(
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 12, 4, 4),
            child: Text(m, style: t.labelLarge),
          ),
        );
      }
      out.add(RowTile(r));
    }
    return out;
  }

  Future<void> _agm(BuildContext context) async {
    final store = BookScope.read(context);
    final today = store.today;
    // The financial year that ended most recently before today.
    final fy = today.month >= 4 ? today.year - 1 : today.year - 2;
    final got = await showDialog<(int, Day)>(
      context: context,
      builder: (_) => _AgmDialog(fy: fy, today: today),
    );
    if (got == null || !context.mounted) return;
    await record(
      context,
      (s, at) => AgmHeld(s, at, clientId, got.$1, got.$2),
      done: 'AGM date recorded.',
    );
  }

  Future<void> _voidEntry(BuildContext context, Event e) async {
    final why = await askText(
      context,
      title: 'Void this entry?',
      label: 'Why?',
      action: 'Void',
    );
    if (why == null || !context.mounted) return;
    await record(context, (s, at) => Voided(s, at, e.seq, why.trim()));
  }
}

String _eventText(Event e) => switch (e) {
  Filed() => 'Filed ${e.on.label}',
  DocsReceived() => 'Documents received ${e.on.label}',
  NotApplicable() => 'Not applicable: ${e.reason}',
  _ => e.type,
};

String _summary(ClientProfile p) {
  if (!p.active) return 'Engagement ended';
  if (p.country == Country.india) {
    return <String>[
      p.inEntity.label,
      p.gst.label,
      if (p.gst != GstScheme.none && p.gstState.isNotEmpty) p.gstState,
      if (p.gst != GstScheme.none) p.turnover.label,
      if (p.tdsNonSalary) 'TDS non-salary',
      if (p.tdsSalary) 'TDS salary',
      if (p.tcs) 'TCS',
      if (p.advanceTax != AdvanceTax.none) 'advance tax: ${p.advanceTax.label}',
      if (p.msme1) 'MSME-1',
    ].join(' · ');
  }
  return <String>[
    p.phTaxpayer.label,
    p.phBusinessTax.label,
    if (p.phEmployer) 'employer',
    if (p.phExpandedWithholding) 'expanded withholding',
    if (p.city.isNotEmpty) p.city,
    'permit by ${p.permitDay} ${monthNames[p.permitMonth - 1]}',
  ].join(' · ');
}

class _AgmDialog extends StatefulWidget {
  const _AgmDialog({required this.fy, required this.today});
  final int fy;
  final Day today;
  @override
  State<_AgmDialog> createState() => _AgmDialogState();
}

class _AgmDialogState extends State<_AgmDialog> {
  late int _fy = widget.fy;
  final TextEditingController _day = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _day.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('AGM held'),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          DropdownButtonFormField<int>(
            initialValue: _fy,
            decoration: const InputDecoration(labelText: 'For the year'),
            items: <DropdownMenuItem<int>>[
              for (var y = widget.fy; y >= widget.fy - 1; y--)
                DropdownMenuItem<int>(
                  value: y,
                  child: Text(
                    'FY $y-${((y + 1) % 100).toString().padLeft(2, '0')}',
                  ),
                ),
            ],
            onChanged: (v) => setState(() => _fy = v ?? _fy),
          ),
          const SizedBox(height: 12),
          DayField(controller: _day, label: 'Held on', error: _error),
        ],
      ),
    ),
    actions: <Widget>[
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: () {
          final e = dayError(_day.text);
          if (e != null) {
            setState(() => _error = e);
            return;
          }
          Navigator.pop(context, (_fy, Day.tryParse(_day.text)!));
        },
        child: const Text('Save'),
      ),
    ],
  );
}
