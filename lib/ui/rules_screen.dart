import 'package:flutter/material.dart';

import '../domain/book.dart';
import '../domain/day.dart';
import '../domain/profile.dart';
import '../domain/rules.dart';
import 'common.dart';
import 'row_tile.dart';

/// Where every date comes from, what the user has checked, holidays,
/// extensions, and the storage.
class RulesScreen extends StatelessWidget {
  const RulesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = BookScope.of(context);
    final book = store.book;
    final t = Theme.of(context).textTheme;
    final children = <Widget>[
      if (store.damaged != null)
        AlertBanner(
          'The stored book could not be read: ${store.damaged}. Nothing new '
          'is saved until you deal with it. Copy the stored text and keep it '
          'safe, then start a new book.',
          action: Wrap(
            spacing: 8,
            children: <Widget>[
              TextButton(
                onPressed: () => copyText(
                  context,
                  store.damagedRaw ?? '',
                  what: 'The stored text',
                ),
                child: const Text('Copy the stored text'),
              ),
              TextButton(
                onPressed: () async {
                  if (await confirm(
                    context,
                    title: 'Start a new, empty book?',
                    body:
                        'The damaged book on this device will be erased. '
                        'Copy its text first if you may need it.',
                    action: 'Erase and start over',
                  )) {
                    await store.startOver();
                  }
                },
                child: const Text('Start a new book'),
              ),
            ],
          ),
        ),
      Text(
        'Dates were checked against the sources below on 22 December 2026. '
        'Rules marked "check current rules" rest on one source or on your '
        'own setting: confirm each after checking it yourself.',
        style: t.bodyMedium,
      ),
      Text(
        'This is a planning aid. It does not file anything and does not make '
        'a client compliant.',
        style: t.bodySmall,
      ),
      for (final country in Country.values) ...<Widget>[
        SectionTitle(country.label),
        for (final r in allRules.where((r) => r.country == country))
          _RuleCard(rule: r, confirmed: book.confirmation(r.id)),
      ],
      const SectionTitle('Philippine non-working days'),
      Text(
        book.holidays.isEmpty
            ? 'No holidays listed. BIR dates move off weekends only until '
                  'you add the proclaimed holidays for the year.'
            : 'BIR dates on these days move to the next working day.',
        style: t.bodySmall,
      ),
      for (final h in book.holidays)
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text('${h.day.longLabel}: ${h.name}'),
          trailing: TextButton(
            onPressed: () => _void(context, h),
            child: const Text('Void'),
          ),
        ),
      Align(
        alignment: Alignment.centerLeft,
        child: OutlinedButton(
          onPressed: () => _addHoliday(context),
          child: const Text('Add a holiday'),
        ),
      ),
      const SectionTitle('Extensions recorded'),
      if (book.extensions.isEmpty)
        Text('None. Record one from a date\'s card.', style: t.bodySmall),
      for (final e in book.extensions)
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text('${ruleById(e.ruleId)?.title} · ${e.slotKey}'),
          subtitle: Text(
            'To ${e.to.label} by ${e.ref}'
            '${e.clientId.isEmpty ? ', all clients' : ', ${book.current(e.clientId)?.name}'}',
          ),
          trailing: TextButton(
            onPressed: () => _void(context, e),
            child: const Text('Void'),
          ),
        ),
      const SectionTitle('Your data'),
      Text(
        'Everything is kept on this device only, in the app\'s own storage, '
        'readable by anyone who can open the app on it. Nothing is sent '
        'anywhere and devices do not sync. ${book.events.length} entries in '
        'the book.',
        style: t.bodySmall,
      ),
    ];
    return Scaffold(
      appBar: AppBar(title: const Text('Rules and sources')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 24),
        children: children,
      ),
    );
  }

  Future<void> _void(BuildContext context, Event e) async {
    final why = await askText(
      context,
      title: 'Void this entry?',
      label: 'Why?',
      action: 'Void',
    );
    if (why == null || !context.mounted) return;
    await record(context, (s, at) => Voided(s, at, e.seq, why.trim()));
  }

  Future<void> _addHoliday(BuildContext context) async {
    final day = await askText(
      context,
      title: 'Add a non-working day',
      label: 'Date (YYYY-MM-DD)',
    );
    if (day == null || !context.mounted) return;
    final d = Day.tryParse(day);
    if (d == null) {
      showMessage(context, dayError(day)!);
      return;
    }
    final name = await askText(
      context,
      title: 'Holiday on ${d.label}',
      label: 'Name and proclamation number',
    );
    if (name == null || !context.mounted) return;
    await record(context, (s, at) => Holiday(s, at, d, name.trim()));
  }
}

class _RuleCard extends StatelessWidget {
  const _RuleCard({required this.rule, required this.confirmed});
  final Rule rule;
  final RuleConfirmed? confirmed;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final needsCheck =
        rule.confidence != Confidence.checked && confirmed == null;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text('${rule.regime.label} · ${rule.title}', style: t.titleSmall),
            Text(rule.dateRule, style: t.bodyMedium),
            if (rule.note.isNotEmpty) Text(rule.note, style: t.bodySmall),
            const SizedBox(height: 4),
            if (needsCheck)
              WarnChip(rule.confidence.label)
            else
              Text(confidenceText(rule, confirmed), style: t.bodySmall),
            for (final s in rule.sources)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: SelectableText(
                  '${s.title} (read ${s.read}): ${s.url}',
                  style: t.bodySmall,
                ),
              ),
            if (rule.confidence != Confidence.checked)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  onPressed: () async {
                    final note = await askText(
                      context,
                      title: 'Confirm ${rule.title}',
                      label: 'What you checked it against',
                      action: 'Confirm',
                    );
                    if (note == null || !context.mounted) return;
                    final today = BookScope.read(context).today;
                    await record(
                      context,
                      (s, at) => RuleConfirmed(s, at, rule.id, today, note),
                      done: 'Confirmed.',
                    );
                  },
                  child: Text(
                    confirmed == null ? 'I checked this date' : 'Check again',
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
