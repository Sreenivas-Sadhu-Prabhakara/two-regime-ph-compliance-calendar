// Misleading way 6: a damaged file that opens as an empty book.
import 'dart:convert';

import 'package:compliance_calendar/domain/book.dart';
import 'package:compliance_calendar/domain/calendar.dart';
import 'package:compliance_calendar/domain/day.dart';
import 'package:compliance_calendar/domain/export.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart';

void main() {
  BookBuilder full() {
    final b = BookBuilder(Day(2027, 1, 5))
      ..client('a', Day(2026, 12, 1), inMonthly)
      ..client('ph', Day(2026, 12, 1), phEmployer);
    final f = b.add(
      (s, at) => Filed(
        s,
        at,
        key('a', 'in-gstr3b-m', 'M2026-11'),
        Day(2026, 12, 19),
        'A',
      ),
    );
    final n = b.add(
      (s, at) => NudgePrepared(
        s,
        at,
        'ph',
        <String>[key('ph', 'ph-1601c', 'M2026-12')],
        'Hi',
        Day(2027, 1, 2),
      ),
    );
    b
      ..add((s, at) => NudgeSent(s, at, n.seq, Day(2027, 1, 3)))
      ..add((s, at) => Voided(s, at, f.seq, 'test'))
      ..add((s, at) => Holiday(s, at, Day(2027, 1, 1), 'New Year'))
      ..add((s, at) => RuleConfirmed(s, at, 'ph-1601c', Day(2027, 1, 2), 'ok'))
      ..add(
        (s, at) => Extended(
          s,
          at,
          'ph-1601c',
          'M2026-12',
          '',
          Day(2027, 1, 20),
          'RMC 1-2027',
        ),
      )
      ..add(
        (s, at) => NotApplicable(
          s,
          at,
          key('a', 'in-gstr1-m', 'M2026-12'),
          'no sales',
        ),
      )
      ..add(
        (s, at) => DocsReceived(
          s,
          at,
          key('a', 'in-gstr3b-m', 'M2026-12'),
          Day(2027, 1, 4),
        ),
      );
    return b;
  }

  test('every entry type survives a save and reload unchanged', () {
    final b = full();
    final text = jsonEncode(b.book.toJson());
    final back = Book.fromJson(jsonDecode(text));
    expect(jsonEncode(back.toJson()), text);
    String board(Book x) => Board(x, b.today, 60).all
        .map((r) => '${r.o.key} ${r.statusText} ${r.docsText} ${r.o.due}')
        .join('\n');
    expect(board(back), board(b.book));
  });

  test('damaged or foreign files are refused, not opened empty', () {
    final good = jsonEncode(full().book.toJson());
    final bad = <String, String>{
      'cut off': good.substring(0, good.length ~/ 2),
      'not an object': '[]',
      'another tool': '{"format":"x","version":1,"events":[]}',
      'newer version': '{"format":"${Book.format}","version":2,"events":[]}',
      'missing entry': good.replaceFirst('"seq":2,', '"seq":3,'),
      'unknown type': good.replaceFirst('"type":"filed"', '"type":"wat"'),
      'bad day': good.replaceFirst('"on":"2026-12-19"', '"on":"2026-02-30"'),
    };
    for (final e in bad.entries) {
      expect(
        () => Book.fromJson(jsonDecode(e.value)),
        throwsFormatException,
        reason: e.key,
      );
    }
  });

  test('CSV quotes commas and neutralises formula cells', () {
    final b = full();
    final rows = Board(b.book, b.today, 60).all;
    final csv = boardCsv(
      rows,
      b.today,
      (id) => id == 'a' ? '=HYPERLINK("x")' : 'Bayani, Inc',
    );
    final lines = csv.split('\r\n');
    expect(lines[1], startsWith('Client,Country,Regime'));
    expect(csv, contains('"\'=HYPERLINK(""x"")"'));
    expect(csv, contains('"Bayani, Inc"'));
    expect(csv, contains('check current rules'));
    expect(lines.length, rows.length + 3);
  });
}
