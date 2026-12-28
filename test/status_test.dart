// Misleading ways 1, 3 and 4: a date silently missing, a false "filed" or
// "on time", and a stale "today".
import 'package:compliance_calendar/domain/book.dart';
import 'package:compliance_calendar/domain/calendar.dart';
import 'package:compliance_calendar/domain/day.dart';
import 'package:compliance_calendar/domain/profile.dart';
import 'package:compliance_calendar/domain/rules.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart';

final String k3b = key('a', 'in-gstr3b-m', 'M2026-11'); // due Sun 20 Dec 2026

BookBuilder _book(Day today) =>
    BookBuilder(today)..client('a', Day(2026, 12, 1), inMonthly);

void main() {
  group('filed, late, on time', () {
    test('filed on the due date is on time; a day later is late', () {
      final b = _book(Day(2026, 12, 29))
        ..add((s, at) => Filed(s, at, k3b, Day(2026, 12, 20), 'ARN1'));
      expect(
        b.row('a', 'in-gstr3b-m', 'M2026-11').standing,
        Standing.filedOnTime,
      );

      final c = _book(Day(2026, 12, 29))
        ..add((s, at) => Filed(s, at, k3b, Day(2026, 12, 21), 'ARN1'));
      final r = c.row('a', 'in-gstr3b-m', 'M2026-11');
      expect(r.standing, Standing.filedLate);
      expect(r.days, 1);
      expect(r.statusText, contains('1 day after the due date'));
    });

    test('a filing date in the future is refused', () {
      final b = _book(Day(2026, 12, 29));
      expect(
        b.tryAdd((s, at) => Filed(s, at, k3b, Day(2026, 12, 30), '')),
        contains('cannot be after today'),
      );
    });

    test('a filing dated before its period starts is refused', () {
      // Review fix: "2025-12-09" typed for a December 2026 filing of the
      // November 2026 return was accepted and read "on time".
      final b = _book(Day(2026, 12, 29));
      expect(
        b.tryAdd((s, at) => Filed(s, at, k3b, Day(2025, 12, 9), '')),
        contains('before the period it covers starts'),
      );
      expect(
        b.tryAdd((s, at) => Filed(s, at, k3b, Day(2026, 11, 30), '')),
        isNull,
      );
      // A business permit can be renewed before its year starts.
      final p = BookBuilder(Day(2026, 12, 29))
        ..client(
          'ph',
          Day(2026, 12, 1),
          const ClientProfile(name: 'P', country: Country.philippines),
        );
      expect(
        p.tryAdd(
          (s, at) => Filed(
            s,
            at,
            key('ph', 'ph-mayor-permit', 'Y2027'),
            Day(2026, 12, 15),
            '',
          ),
        ),
        isNull,
      );
    });

    test('a second "filed" is refused until the first is voided', () {
      final b = _book(Day(2026, 12, 29));
      final first = b.add(
        (s, at) => Filed(s, at, k3b, Day(2026, 12, 18), 'ARN1'),
      );
      expect(
        b.tryAdd((s, at) => Filed(s, at, k3b, Day(2026, 12, 22), 'ARN2')),
        contains('Already marked filed'),
      );
      b.add((s, at) => Voided(s, at, first.seq, 'wrong client'));
      // The voided entry stays in the book, marked.
      expect(b.book.bySeq(first.seq), isA<Filed>());
      expect(b.book.isLive(first.seq), isFalse);
      expect(b.row('a', 'in-gstr3b-m', 'M2026-11').standing, Standing.overdue);
      b.add((s, at) => Filed(s, at, k3b, Day(2026, 12, 22), 'ARN2'));
      expect(
        b.row('a', 'in-gstr3b-m', 'M2026-11').standing,
        Standing.filedLate,
      );
    });

    test('a void must say why, and cannot be voided itself', () {
      final b = _book(Day(2026, 12, 29));
      final f = b.add((s, at) => Filed(s, at, k3b, Day(2026, 12, 18), ''));
      expect(
        b.tryAdd((s, at) => Voided(s, at, f.seq, ' ')),
        contains('Say why'),
      );
      final v = b.add((s, at) => Voided(s, at, f.seq, 'typo'));
      expect(
        b.tryAdd((s, at) => Voided(s, at, v.seq, 'undo')),
        contains('cannot be voided'),
      );
      expect(
        b.tryAdd((s, at) => Voided(s, at, f.seq, 'again')),
        contains('already void'),
      );
    });

    test('filed with no due date is not called on time', () {
      final b = BookBuilder(Day(2027, 1, 20))
        ..client('ph', Day(2026, 12, 1), phEmployer);
      b.add(
        (s, at) => Filed(
          s,
          at,
          key('ph', 'ph-sss', 'M2026-12'),
          Day(2027, 1, 10),
          'PRN',
        ),
      );
      final r = b.row('ph', 'ph-sss', 'M2026-12');
      expect(r.standing, Standing.filedNoDate);
      expect(r.statusText, contains('unknown'));
    });

    test('not applicable needs a reason and closes the row', () {
      final b = _book(Day(2026, 12, 29));
      expect(
        b.tryAdd((s, at) => NotApplicable(s, at, k3b, '')),
        contains('Say why'),
      );
      b.add((s, at) => NotApplicable(s, at, k3b, 'registration cancelled'));
      final r = b.row('a', 'in-gstr3b-m', 'M2026-11');
      expect(r.standing, Standing.notApplicable);
      expect(r.standing.needsAction, isFalse);
    });
  });

  group('replay order', () {
    test('an extension recorded after the filing gives the same result as '
        'one recorded before it', () {
      Extended ext(int s, DateTime at) => Extended(
        s,
        at,
        'in-gstr3b-m',
        'M2026-11',
        '',
        Day(2026, 12, 27),
        'Notification 99/2026-CT',
      );
      Filed filed(int s, DateTime at) =>
          Filed(s, at, k3b, Day(2026, 12, 24), 'ARN');

      final before = _book(Day(2026, 12, 29))
        ..add(ext)
        ..add(filed);
      final after = _book(Day(2026, 12, 29))
        ..add(filed)
        ..add(ext);
      for (final b in <BookBuilder>[before, after]) {
        final r = b.row('a', 'in-gstr3b-m', 'M2026-11');
        expect(r.o.due, Day(2026, 12, 27));
        expect(r.o.statutory, Day(2026, 12, 20));
        expect(r.standing, Standing.filedOnTime);
      }
    });

    test('a late void gives the same board as never having the entry', () {
      final clean = _book(Day(2026, 12, 29))
        ..add((s, at) => Filed(s, at, k3b, Day(2026, 12, 19), 'A'));
      final messy = _book(Day(2026, 12, 29));
      final wrong = messy.add(
        (s, at) => Filed(s, at, k3b, Day(2026, 12, 25), 'WRONG'),
      );
      messy
        ..add(
          (s, at) => DocsReceived(
            s,
            at,
            key('a', 'in-gstr1-m', 'M2026-11'),
            Day(2026, 12, 5),
          ),
        )
        ..add((s, at) => Voided(s, at, wrong.seq, 'wrong date'))
        ..add((s, at) => Filed(s, at, k3b, Day(2026, 12, 19), 'A'));
      String summary(BookBuilder b) => Board(b.book, b.today, 60).all
          .where((r) => r.o.rule.id == 'in-gstr3b-m')
          .map((r) => '${r.o.key} ${r.standing} ${r.days}')
          .join('\n');
      expect(summary(messy), summary(clean));
    });

    test('a client-specific extension beats one for everybody', () {
      final b = _book(Day(2026, 12, 29))
        ..add(
          (s, at) => Extended(
            s,
            at,
            'in-gstr3b-m',
            'M2026-11',
            '',
            Day(2026, 12, 24),
            'N1',
          ),
        )
        ..add(
          (s, at) => Extended(
            s,
            at,
            'in-gstr3b-m',
            'M2026-11',
            'a',
            Day(2026, 12, 31),
            'State order',
          ),
        );
      expect(b.row('a', 'in-gstr3b-m', 'M2026-11').o.due, Day(2026, 12, 31));
    });
  });

  group('today', () {
    test('the same book read on a later day shows the date overdue', () {
      final b = _book(Day(2026, 12, 19));
      expect(b.row('a', 'in-gstr3b-m', 'M2026-11').standing, Standing.dueSoon);
      b.today = Day(2026, 12, 20);
      expect(b.row('a', 'in-gstr3b-m', 'M2026-11').standing, Standing.dueToday);
      b.today = Day(2026, 12, 21);
      final r = b.row('a', 'in-gstr3b-m', 'M2026-11');
      expect(r.standing, Standing.overdue);
      expect(r.statusText, 'Overdue by 1 day');
    });

    test('due soon is up to 7 days ahead', () {
      final b = _book(Day(2026, 12, 13));
      expect(b.row('a', 'in-gstr3b-m', 'M2026-11').standing, Standing.dueSoon);
      b.today = Day(2026, 12, 12);
      expect(b.row('a', 'in-gstr3b-m', 'M2026-11').standing, Standing.upcoming);
    });
  });

  group('nothing missing reads as all clear', () {
    test('the board puts dates not set and overdue first', () {
      final b = BookBuilder(Day(2027, 1, 5))
        ..client('a', Day(2026, 12, 1), inMonthly)
        ..client('ph', Day(2026, 12, 1), phEmployer);
      final board = Board(b.book, b.today, 30);
      final first = board.attention.first;
      expect(first.standing, Standing.dateNotSet);
      expect(board.count(Standing.overdue), greaterThan(0));
      expect(board.attention.every((r) => r.standing.needsAction), isTrue);
    });

    test('a profile change that drops a recorded filing names it first', () {
      final b = _book(Day(2026, 12, 29))
        ..add((s, at) => Filed(s, at, k3b, Day(2026, 12, 19), 'ARN'));
      final next = b.book
          .append(
            ProfileSet(
              b.book.nextSeq,
              DateTime(2026, 12, 29),
              'a',
              Day(2026, 12, 1),
              const ClientProfile(name: 'Asha Traders', country: Country.india),
            ),
            b.today,
          )
          .book!;
      final impact = profileChangeImpact(
        b.book,
        next,
        'a',
        b.today,
        Day(2027, 2, 27),
      );
      expect(impact, hasLength(1));
      expect(impact.single, contains('GSTR-3B, Nov 2026'));
      expect(impact.single, contains('no longer be in the calendar'));
      // After saving, the entry is still found as an orphan.
      expect(Board(next, b.today, 60).orphanKeys, <String>[k3b]);
    });

    test('a later profile version leaves recorded history alone', () {
      final b = _book(Day(2026, 12, 29))
        ..add((s, at) => Filed(s, at, k3b, Day(2026, 12, 19), 'ARN'));
      final next = b.book
          .append(
            ProfileSet(
              b.book.nextSeq,
              DateTime(2026, 12, 29),
              'a',
              Day(2027, 1, 1),
              const ClientProfile(name: 'Asha Traders', country: Country.india),
            ),
            b.today,
          )
          .book!;
      expect(
        profileChangeImpact(b.book, next, 'a', b.today, Day(2027, 2, 27)),
        isEmpty,
      );
      expect(
        rowFor(next, b.row('a', 'in-gstr3b-m', 'M2026-11').o, b.today).standing,
        Standing.filedOnTime,
      );
    });

    test('an inactive client stops getting new dates from the version day', () {
      final b = _book(Day(2026, 12, 29))
        ..client(
          'a',
          Day(2027, 1, 1),
          const ClientProfile(
            name: 'Asha Traders',
            country: Country.india,
            active: false,
            gst: GstScheme.monthly,
            gstState: 'Karnataka',
          ),
        );
      final keys = b
          .rows('a', until: Day(2027, 3, 31))
          .map((r) => r.o.slot.key);
      expect(keys, contains('M2026-12'));
      expect(keys, isNot(contains('M2027-01')));
    });

    test('rules that are not double-checked show as unconfirmed until the '
        'user confirms them', () {
      final b = BookBuilder(Day(2027, 1, 2))
        ..client('ph', Day(2026, 12, 1), phEmployer);
      final r = b.row('ph', 'ph-1601c', 'M2026-12');
      expect(ruleById('ph-1601c')!.confidence, isNot(Confidence.checked));
      expect(r.unconfirmed, isTrue);
      b.add(
        (s, at) => RuleConfirmed(
          s,
          at,
          'ph-1601c',
          Day(2027, 1, 2),
          'BIR calendar Jan 2027',
        ),
      );
      expect(b.row('ph', 'ph-1601c', 'M2026-12').unconfirmed, isFalse);
    });
  });

  group('look-alike clients', () {
    test('case, spaces, dots and Pvt Ltd spellings are one name', () {
      expect(
        lookalikes('A.B.C. Traders Pvt. Ltd.', <String>[
          'abc traders private limited',
          'XYZ',
        ]),
        <String>['abc traders private limited'],
      );
      expect(lookalikes('Asha', <String>['Asha Traders']), <String>[
        'Asha Traders',
      ]);
      expect(
        lookalikes('Ash', <String>['Asha Traders']),
        isEmpty,
        reason: 'too short to call it the same',
      );
    });
  });
}
