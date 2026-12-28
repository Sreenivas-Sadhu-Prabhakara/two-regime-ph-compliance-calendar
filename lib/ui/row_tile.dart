import 'package:flutter/material.dart';

import '../domain/book.dart';
import '../domain/calendar.dart';
import '../domain/day.dart';
import '../domain/rules.dart';
import 'common.dart';
import 'theme.dart';

/// One dated obligation as a card: stacked lines, so nothing is cut off on a
/// phone.
class RowTile extends StatelessWidget {
  const RowTile(this.row, {this.clientName, super.key});

  final DueRow row;

  /// Shown on the board, where rows from many clients mix.
  final String? clientName;

  @override
  Widget build(BuildContext context) {
    final o = row.o;
    final t = Theme.of(context).textTheme;
    final c = Theme.of(context).colorScheme;
    final ink = AppTheme.standingInk(row.standing, c);
    return Card(
      child: InkWell(
        onTap: () => showModalBottomSheet<void>(
          context: context,
          isScrollControlled: true,
          showDragHandle: true,
          builder: (_) => OccurrenceSheet(occurrenceKey: o.key),
        ),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              if (clientName != null)
                Text(
                  '$clientName · ${o.rule.country.code}',
                  style: t.labelLarge,
                ),
              Text('${o.form} · ${o.periodLabel}', style: t.titleSmall),
              Text(
                o.due == null ? 'Due: not set' : 'Due ${o.due!.longLabel}',
                style: t.bodyMedium,
              ),
              if (o.movedFrom != null)
                Text(
                  'Moved from ${o.movedFrom!.longLabel} (weekend or holiday)',
                  style: t.bodySmall,
                ),
              if (o.extension != null)
                Text(
                  'Extended from ${o.statutory?.label ?? 'not set'} by '
                  '${o.extension!.ref}',
                  style: t.bodySmall,
                ),
              const SizedBox(height: 4),
              Text(
                row.statusText,
                style: t.bodyMedium?.copyWith(
                  color: ink,
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (!row.standing.closed) Text(row.docsText, style: t.bodySmall),
              if (row.unconfirmed) ...<Widget>[
                const SizedBox(height: 4),
                WarnChip(o.rule.confidence.label),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Everything about one occurrence, and the entries the user can record.
class OccurrenceSheet extends StatelessWidget {
  const OccurrenceSheet({required this.occurrenceKey, super.key});

  final String occurrenceKey;

  @override
  Widget build(BuildContext context) {
    final store = BookScope.of(context);
    final book = store.book;
    final k = splitKey(occurrenceKey)!;
    final today = store.today;
    final cal = calendarFor(book, k.clientId, today.addDays(800));
    final matches = cal.occurrences.where((o) => o.key == occurrenceKey);
    final t = Theme.of(context).textTheme;
    if (matches.isEmpty) {
      return const Padding(
        padding: EdgeInsets.all(24),
        child: Text('This date is no longer in the client\'s calendar.'),
      );
    }
    final o = matches.first;
    final row = rowFor(book, o, today);
    final name = book.current(k.clientId)?.name ?? '';

    Widget entryLine(Event e, String text) {
      return Row(
        children: <Widget>[
          Expanded(child: Text(text)),
          TextButton(
            onPressed: () => _void(context, e),
            child: const Text('Void'),
          ),
        ],
      );
    }

    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          16,
          0,
          16,
          16 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(name, style: t.labelLarge),
            Text('${o.form} · ${o.periodLabel}', style: t.titleLarge),
            const SizedBox(height: 8),
            Text(
              o.due == null
                  ? 'Due date not set: ${o.missing}.'
                  : 'Due ${o.due!.longLabel}',
            ),
            if (o.statutory != null && o.statutory != o.due)
              Text('Statutory date ${o.statutory!.longLabel}'),
            Text(row.statusText),
            if (!row.standing.closed) Text(row.docsText),
            const SizedBox(height: 8),
            Text('Basis: ${o.basis}', style: t.bodySmall),
            Text('Date rule: ${o.rule.dateRule}', style: t.bodySmall),
            if (o.rule.note.isNotEmpty) Text(o.rule.note, style: t.bodySmall),
            if (row.unconfirmed) ...<Widget>[
              const SizedBox(height: 4),
              WarnChip(o.rule.confidence.label),
              Text(
                'Not confirmed: check the date against the current '
                'rules, then confirm it on the Rules tab.',
                style: t.bodySmall,
              ),
            ],
            const SectionTitle('Recorded'),
            if (row.filed != null)
              entryLine(
                row.filed!,
                'Filed ${row.filed!.on.label}'
                '${row.filed!.ref.isEmpty ? '' : ', ref ${row.filed!.ref}'}',
              ),
            if (book.docs(o.key) != null)
              entryLine(
                book.docs(o.key)!,
                'Documents received ${book.docs(o.key)!.on.label}',
              ),
            if (row.na != null)
              entryLine(row.na!, 'Not applicable: ${row.na!.reason}'),
            if (o.extension != null)
              entryLine(
                o.extension!,
                'Extended to ${o.extension!.to.label} (${o.extension!.ref}'
                '${o.extension!.clientId.isEmpty ? ', all clients' : ', this client'})',
              ),
            if (row.filed == null &&
                row.na == null &&
                book.docs(o.key) == null &&
                o.extension == null)
              const Text('Nothing recorded yet.'),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                if (row.filed == null && row.na == null)
                  FilledButton(
                    onPressed: () => _filed(context, o),
                    child: const Text('Mark filed'),
                  ),
                if (book.docs(o.key) == null && row.filed == null)
                  OutlinedButton(
                    onPressed: () => _docs(context, o),
                    child: const Text('Documents received'),
                  ),
                if (row.filed == null && row.na == null)
                  OutlinedButton(
                    onPressed: () => _na(context, o),
                    child: const Text('Not applicable'),
                  ),
                if (o.extension == null && o.due != null)
                  OutlinedButton(
                    onPressed: () => _extend(context, o),
                    child: const Text('Record an extension'),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _void(BuildContext context, Event e) async {
    final why = await askText(
      context,
      title: 'Void this entry?',
      label: 'Why was it wrong?',
      action: 'Void',
    );
    if (why == null || !context.mounted) return;
    await record(
      context,
      (s, at) => Voided(s, at, e.seq, why.trim()),
      done: 'Voided. The entry stays in the book, marked void.',
    );
  }

  Future<void> _filed(BuildContext context, Occurrence o) async {
    final store = BookScope.read(context);
    final got = await showDialog<(Day, String)>(
      context: context,
      builder: (_) => _DayAndTextDialog(
        title: 'Mark ${o.form} filed',
        dayLabel: 'Filed or paid on',
        textLabel: 'Acknowledgement / ARN / reference (optional)',
        initial: store.today,
      ),
    );
    if (got == null || !context.mounted) return;
    await record(
      context,
      (s, at) => Filed(s, at, o.key, got.$1, got.$2.trim()),
      done: 'Marked filed.',
    );
  }

  Future<void> _docs(BuildContext context, Occurrence o) async {
    final store = BookScope.read(context);
    final got = await showDialog<(Day, String)>(
      context: context,
      builder: (_) => _DayAndTextDialog(
        title: 'Documents received',
        dayLabel: 'Received on',
        initial: store.today,
      ),
    );
    if (got == null || !context.mounted) return;
    await record(context, (s, at) => DocsReceived(s, at, o.key, got.$1));
  }

  Future<void> _na(BuildContext context, Occurrence o) async {
    final why = await askText(
      context,
      title: 'Not applicable',
      label: 'Why does it not apply this period?',
    );
    if (why == null || !context.mounted) return;
    await record(context, (s, at) => NotApplicable(s, at, o.key, why.trim()));
  }

  Future<void> _extend(BuildContext context, Occurrence o) async {
    final got = await showDialog<(Day, String, bool)>(
      context: context,
      builder: (_) => _ExtensionDialog(o: o),
    );
    if (got == null || !context.mounted) return;
    await record(
      context,
      (s, at) => Extended(
        s,
        at,
        o.rule.id,
        o.slot.key,
        got.$3 ? '' : o.clientId,
        got.$1,
        got.$2.trim(),
      ),
      done: 'Extension recorded.',
    );
  }
}

class _DayAndTextDialog extends StatefulWidget {
  const _DayAndTextDialog({
    required this.title,
    required this.dayLabel,
    required this.initial,
    this.textLabel,
  });

  final String title;
  final String dayLabel;
  final String? textLabel;
  final Day initial;

  @override
  State<_DayAndTextDialog> createState() => _DayAndTextDialogState();
}

class _DayAndTextDialogState extends State<_DayAndTextDialog> {
  late final TextEditingController _day = TextEditingController(
    text: widget.initial.iso,
  );
  final TextEditingController _text = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _day.dispose();
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.title),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          DayField(controller: _day, label: widget.dayLabel, error: _error),
          if (widget.textLabel != null) ...<Widget>[
            const SizedBox(height: 12),
            TextField(
              controller: _text,
              decoration: InputDecoration(labelText: widget.textLabel),
            ),
          ],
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
          Navigator.pop(context, (Day.tryParse(_day.text)!, _text.text));
        },
        child: const Text('Save'),
      ),
    ],
  );
}

class _ExtensionDialog extends StatefulWidget {
  const _ExtensionDialog({required this.o});
  final Occurrence o;
  @override
  State<_ExtensionDialog> createState() => _ExtensionDialogState();
}

class _ExtensionDialogState extends State<_ExtensionDialog> {
  final TextEditingController _day = TextEditingController();
  final TextEditingController _ref = TextEditingController();
  bool _all = true;
  String? _error;

  @override
  void dispose() {
    _day.dispose();
    _ref.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text('Extension of ${widget.o.form}, ${widget.o.periodLabel}'),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          DayField(controller: _day, label: 'Extended to', error: _error),
          const SizedBox(height: 12),
          TextField(
            controller: _ref,
            decoration: const InputDecoration(
              labelText: 'Notification or circular number',
            ),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            value: _all,
            onChanged: (v) => setState(() => _all = v),
            title: const Text('For every client'),
            subtitle: Text(
              _all
                  ? 'All clients with this ${widget.o.rule.country.label} '
                        'date'
                  : 'Only this client (e.g. a State-specific extension)',
            ),
          ),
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
          Navigator.pop(context, (Day.tryParse(_day.text)!, _ref.text, _all));
        },
        child: const Text('Save'),
      ),
    ],
  );
}

/// The confidence words for a rule, for lists.
String confidenceText(Rule r, RuleConfirmed? c) => c == null
    ? r.confidence.label
    : 'You confirmed it ${c.on.label}${c.note.isEmpty ? '' : ': ${c.note}'}';
