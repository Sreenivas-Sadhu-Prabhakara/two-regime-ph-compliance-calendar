import 'package:flutter/material.dart';

import '../domain/book.dart';
import '../domain/calendar.dart';
import '../domain/nudge.dart';
import 'common.dart';

/// Writes a document-request message for one client. The app never sends
/// it: the user opens it in their own WhatsApp or mail, then marks it sent.
class NudgeScreen extends StatefulWidget {
  const NudgeScreen({required this.clientId, super.key});
  final String clientId;

  @override
  State<NudgeScreen> createState() => _NudgeScreenState();
}

class _NudgeScreenState extends State<NudgeScreen> {
  int _lead = 10;
  final Set<String> _picked = <String>{};
  final TextEditingController _text = TextEditingController();
  bool _edited = false;
  bool _init = false;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  List<DueRow> _candidates() {
    final store = BookScope.read(context);
    final today = store.today;
    return nudgeCandidates(
      rowsFor(store.book, widget.clientId, today, today.addDays(_lead)),
      today,
      _lead,
    );
  }

  void _recompose() {
    final store = BookScope.read(context);
    final rows = _candidates().where((r) => _picked.contains(r.o.key)).toList();
    _text.text = rows.isEmpty
        ? ''
        : composeNudge(store.book.current(widget.clientId)!, rows, store.today);
    _edited = false;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_init) return;
    _init = true;
    _picked.addAll(_candidates().map((r) => r.o.key));
    _recompose();
  }

  Future<void> _save() async {
    final store = BookScope.read(context);
    final keys = _picked.toList();
    final ok = await record(
      context,
      (s, at) =>
          NudgePrepared(s, at, widget.clientId, keys, _text.text, store.today),
      done: 'Request written. Send it, then mark it sent on the Requests tab.',
    );
    if (ok && mounted) {
      final n = store.book.nudges(widget.clientId).last;
      await Navigator.pushReplacement(
        context,
        MaterialPageRoute<void>(builder: (_) => NudgeDetail(nudgeSeq: n.seq)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = BookScope.of(context);
    final p = store.book.current(widget.clientId)!;
    final rows = _candidates();
    final t = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: Text('Request documents: ${p.name}')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: <Widget>[
          Text(
            'Open dates without documents, overdue or due within:',
            style: t.bodyMedium,
          ),
          const SizedBox(height: 8),
          SegmentedButton<int>(
            segments: const <ButtonSegment<int>>[
              ButtonSegment<int>(value: 10, label: Text('10 days')),
              ButtonSegment<int>(value: 20, label: Text('20 days')),
              ButtonSegment<int>(value: 45, label: Text('45 days')),
            ],
            selected: <int>{_lead},
            onSelectionChanged: (s) => setState(() {
              _lead = s.first;
              _picked
                ..clear()
                ..addAll(_candidates().map((r) => r.o.key));
              _recompose();
            }),
          ),
          const SizedBox(height: 8),
          if (rows.isEmpty)
            const Text(
              'Nothing to ask for in this window: every open date either has '
              'its documents or is further away. Dates with no date set are '
              'not included; set them in the profile first.',
            ),
          for (final r in rows)
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              value: _picked.contains(r.o.key),
              onChanged: (v) => setState(() {
                if (v ?? false) {
                  _picked.add(r.o.key);
                } else {
                  _picked.remove(r.o.key);
                }
                if (!_edited) _recompose();
              }),
              title: Text('${r.o.form} · ${r.o.periodLabel}'),
              subtitle: Text('${r.statusText}\n${r.docsText}'),
              isThreeLine: true,
            ),
          const SizedBox(height: 12),
          TextField(
            controller: _text,
            minLines: 6,
            maxLines: 16,
            onChanged: (_) => _edited = true,
            decoration: const InputDecoration(
              labelText: 'Message (edit before saving)',
              alignLabelWithHint: true,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'The document lists are this tool\'s suggestions, not a legal '
            'requirement. Edit them to suit the client.',
            style: t.bodySmall,
          ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: _picked.isEmpty || _text.text.trim().isEmpty
                ? null
                : _save,
            child: const Text('Save as written'),
          ),
        ],
      ),
    );
  }
}

/// One written request: open it in WhatsApp or mail, copy it, mark it sent.
class NudgeDetail extends StatelessWidget {
  const NudgeDetail({required this.nudgeSeq, super.key});
  final int nudgeSeq;

  @override
  Widget build(BuildContext context) {
    final store = BookScope.of(context);
    final book = store.book;
    final n = book.bySeq(nudgeSeq)! as NudgePrepared;
    final p = book.current(n.clientId)!;
    final sent = book.sentOf(n.seq);
    final voided = book.voidOf(n.seq);
    final wa = whatsappLink(p, n.text);
    final mail = mailtoLink(p, 'Documents needed', n.text);
    final t = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: Text('Request to ${p.name}')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: <Widget>[
          Text(
            voided != null
                ? 'Void: ${voided.reason}'
                : sent != null
                ? 'Marked sent by you on ${sent.on.label}'
                : 'Written ${n.on.label}. Not marked sent: this app sends '
                      'nothing itself.',
            style: t.titleSmall,
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: SelectableText(n.text),
            ),
          ),
          const SizedBox(height: 12),
          if (wa != null) ...<Widget>[
            Text('WhatsApp link (tap on your phone):', style: t.bodySmall),
            SelectableText(wa, style: t.bodySmall),
          ] else
            Text(
              'No WhatsApp link: the client has no full phone number with '
              'country code.',
              style: t.bodySmall,
            ),
          if (mail != null) ...<Widget>[
            const SizedBox(height: 8),
            Text('E-mail link:', style: t.bodySmall),
            SelectableText(mail, style: t.bodySmall),
          ],
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              OutlinedButton.icon(
                onPressed: () => shareText(context, n.text),
                icon: const Icon(Icons.share),
                label: const Text('Share…'),
              ),
              OutlinedButton.icon(
                onPressed: () => copyText(context, n.text, what: 'The message'),
                icon: const Icon(Icons.copy),
                label: const Text('Copy message'),
              ),
              if (wa != null)
                OutlinedButton.icon(
                  onPressed: () => copyText(context, wa, what: 'The link'),
                  icon: const Icon(Icons.link),
                  label: const Text('Copy WhatsApp link'),
                ),
            ],
          ),
          const SizedBox(height: 16),
          if (voided == null && sent == null)
            FilledButton(
              onPressed: () => record(
                context,
                (s, at) => NudgeSent(s, at, n.seq, store.today),
                done: 'Marked sent today.',
              ),
              child: const Text('I sent it today'),
            ),
          if (voided == null)
            TextButton(
              onPressed: () async {
                final target = sent ?? n;
                final why = await askText(
                  context,
                  title: sent != null ? 'Undo "sent"?' : 'Void this request?',
                  label: 'Why?',
                  action: 'Void',
                );
                if (why == null || !context.mounted) return;
                await record(
                  context,
                  (s, at) => Voided(s, at, target.seq, why),
                );
              },
              child: Text(
                sent != null ? 'It was not sent' : 'Void this request',
              ),
            ),
        ],
      ),
    );
  }
}

/// Every request written, newest first, with what became of it.
class RequestsScreen extends StatelessWidget {
  const RequestsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final book = BookScope.of(context).book;
    final all = book.allNudges;
    return Scaffold(
      appBar: AppBar(title: const Text('Document requests')),
      body: all.isEmpty
          ? const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'No requests yet. Open a client and tap "Request '
                  'documents".',
                ),
              ),
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 24),
              children: <Widget>[
                for (final n in all)
                  Card(
                    child: ListTile(
                      title: Text(book.current(n.clientId)?.name ?? ''),
                      subtitle: Text(
                        '${n.keys.length} '
                        '${n.keys.length == 1 ? 'filing' : 'filings'} · '
                        'written ${n.on.label} · '
                        '${book.voidOf(n.seq) != null
                            ? 'void'
                            : book.sentOf(n.seq) != null
                            ? 'marked sent ${book.sentOf(n.seq)!.on.label}'
                            : 'NOT marked sent'}',
                      ),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute<void>(
                          builder: (_) => NudgeDetail(nudgeSeq: n.seq),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
    );
  }
}
