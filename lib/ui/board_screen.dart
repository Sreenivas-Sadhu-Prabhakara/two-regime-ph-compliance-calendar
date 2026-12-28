import 'package:flutter/material.dart';

import '../domain/book.dart';
import '../domain/calendar.dart';
import '../domain/export.dart';
import 'common.dart';
import 'row_tile.dart';

/// Every client's dates that need action, most urgent first.
class BoardScreen extends StatelessWidget {
  const BoardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = BookScope.of(context);
    final book = store.book;
    final today = store.today;
    final board = Board(book, today, store.horizonDays);
    final t = Theme.of(context).textTheme;
    final attention = board.attention;
    final clients = book.clientIds.length;
    String name(String id) => book.current(id)?.name ?? id;
    final orphans = board.orphanKeys;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Status board'),
        actions: <Widget>[
          IconButton(
            tooltip: 'Export the board as CSV',
            icon: const Icon(Icons.ios_share),
            onPressed: board.all.isEmpty
                ? null
                : () => shareText(
                    context,
                    boardCsv(board.all, today, name),
                    fileName: 'compliance-board-${today.iso}.csv',
                  ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 24),
        children: <Widget>[
          if (store.damaged != null)
            AlertBanner(
              'The stored book could not be read (${store.damaged}). It has '
              'not been overwritten. Go to the Rules tab to copy it out.',
            ),
          if (!store.isPersistent)
            const AlertBanner(
              'This device gave the app no storage: entries will be lost '
              'when the app closes.',
            ),
          Text('As of ${today.longLabel}', style: t.titleMedium),
          Text(
            'Dates from each client\'s start day to '
            '${today.addDays(store.horizonDays).label}.',
            style: t.bodySmall,
          ),
          const SizedBox(height: 8),
          SegmentedButton<int>(
            segments: const <ButtonSegment<int>>[
              ButtonSegment<int>(value: 30, label: Text('30 days')),
              ButtonSegment<int>(value: 60, label: Text('60 days')),
              ButtonSegment<int>(value: 120, label: Text('120 days')),
            ],
            selected: <int>{store.horizonDays},
            onSelectionChanged: (s) => store.setHorizon(s.first),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 12,
            runSpacing: 4,
            children: <Widget>[
              for (final s in <Standing>[
                Standing.overdue,
                Standing.dateNotSet,
                Standing.dueToday,
                Standing.dueSoon,
                Standing.upcoming,
                Standing.filedLate,
              ])
                Text('${s.label}: ${board.count(s)}', style: t.bodyMedium),
            ],
          ),
          if (orphans.isNotEmpty) ...<Widget>[
            const SizedBox(height: 8),
            AlertBanner(
              '${orphans.length} recorded status '
              '${orphans.length == 1 ? 'entry no longer matches' : 'entries no longer match'} '
              'any date, because a client profile changed: '
              '${orphans.map((k) => _orphanLabel(book, k)).join('; ')}. '
              'Void them or correct the profile.',
            ),
          ],
          const SectionTitle('Needs action'),
          if (clients == 0)
            const Text(
              'No clients yet. Add one on the Clients tab; its dates will '
              'appear here.',
            )
          else if (attention.isEmpty)
            Text(
              'Nothing overdue, due within $dueSoonDays days, or missing a '
              'date across $clients '
              '${clients == 1 ? 'client' : 'clients'} '
              '(${board.all.length} dates checked). This covers only the '
              'obligations this tool knows; see each client\'s "not in this '
              'calendar" list.',
            )
          else
            for (final r in attention)
              RowTile(r, clientName: name(r.o.clientId)),
          if (board.count(Standing.upcoming) > 0) ...<Widget>[
            const SectionTitle('Later'),
            for (final r in board.all.where(
              (r) => r.standing == Standing.upcoming,
            ))
              RowTile(r, clientName: name(r.o.clientId)),
          ],
        ],
      ),
    );
  }
}

String _orphanLabel(Book book, String key) {
  final k = splitKey(key);
  if (k == null) return key;
  return '${book.current(k.clientId)?.name ?? k.clientId} ${k.ruleId} '
      '${k.slotKey}';
}
