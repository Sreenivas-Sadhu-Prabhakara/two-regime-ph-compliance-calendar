// Misleading way 2: a wrong due date for the period. Every expected date
// below was worked out by hand from the rule and a wall calendar, not from
// the code.
import 'package:compliance_calendar/domain/book.dart';
import 'package:compliance_calendar/domain/calendar.dart';
import 'package:compliance_calendar/domain/day.dart';
import 'package:compliance_calendar/domain/profile.dart';
import 'package:compliance_calendar/domain/rules.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart';

void main() {
  group('India', () {
    test('monthly GSTR-1 and GSTR-3B; a Sunday date does not move', () {
      final b = BookBuilder(Day(2026, 12, 10))
        ..client('a', Day(2026, 12, 1), inMonthly);
      expect(b.row('a', 'in-gstr1-m', 'M2026-11').o.due, Day(2026, 12, 11));
      final r = b.row('a', 'in-gstr3b-m', 'M2026-11');
      // 20 December 2026 is a Sunday; GST dates stay put.
      expect(Day(2026, 12, 20).weekday, DateTime.sunday);
      expect(r.o.due, Day(2026, 12, 20));
      expect(r.o.movedFrom, isNull);
    });

    test('quarterly GSTR-3B is the 22nd or 24th by State', () {
      final b = BookBuilder(Day(2027, 1, 2))
        ..client(
          'mh',
          Day(2026, 12, 1),
          const ClientProfile(
            name: 'Pune Paper',
            country: Country.india,
            gst: GstScheme.qrmp,
            gstState: 'Maharashtra',
          ),
        )
        ..client(
          'dl',
          Day(2026, 12, 1),
          const ClientProfile(
            name: 'Delhi Dyes',
            country: Country.india,
            gst: GstScheme.qrmp,
            gstState: 'Delhi',
          ),
        );
      expect(b.row('mh', 'in-gstr3b-q', 'Q2026-10').o.due, Day(2027, 1, 22));
      expect(b.row('dl', 'in-gstr3b-q', 'Q2026-10').o.due, Day(2027, 1, 24));
      expect(b.row('mh', 'in-gstr1-q', 'Q2026-10').o.due, Day(2027, 1, 13));
    });

    test('a QRMP client with no State is refused, not given a guessed day', () {
      final b = BookBuilder(Day(2026, 12, 29));
      final err = b.tryAdd(
        (s, at) => _profile(
          s,
          at,
          'x',
          const ClientProfile(
            name: 'No State',
            country: Country.india,
            gst: GstScheme.qrmp,
          ),
        ),
      );
      expect(err, contains('GST State'));
    });

    test('PMT-06 only for months 1 and 2 of a quarter', () {
      final b = BookBuilder(Day(2026, 10, 1))
        ..client(
          'q',
          Day(2026, 4, 1),
          const ClientProfile(
            name: 'Q',
            country: Country.india,
            gst: GstScheme.qrmp,
            gstState: 'Goa',
          ),
        );
      final keys = b
          .rows('q', until: Day(2026, 10, 31))
          .where((r) => r.o.rule.id == 'in-pmt06')
          .map((r) => '${r.o.slot.key}=${r.o.due}')
          .toList();
      expect(keys, <String>[
        'M2026-04=2026-05-25',
        'M2026-05=2026-06-25',
        'M2026-07=2026-08-25',
        'M2026-08=2026-09-25',
      ]);
    });

    test('TDS: March deposit by 30 April, others by the 7th', () {
      final b = BookBuilder(Day(2026, 5, 1))
        ..client(
          't',
          Day(2026, 3, 1),
          const ClientProfile(
            name: 'T',
            country: Country.india,
            tdsNonSalary: true,
          ),
        );
      expect(b.row('t', 'in-tds-deposit', 'M2026-03').o.due, Day(2026, 4, 30));
      expect(b.row('t', 'in-tds-deposit', 'M2026-02').o.due, Day(2026, 3, 7));
    });

    test('TCS collected in March is due 7 April; March TDS 30 April', () {
      // Review fix: a TCS collector was shown 30 April for March. Rule 37CA
      // of the 1962 Rules gives 7 April; sources differ for the 2026 Rules,
      // so the earlier date is kept.
      final b = BookBuilder(Day(2026, 5, 1))
        ..client(
          'c',
          Day(2026, 3, 1),
          const ClientProfile(name: 'C', country: Country.india, tcs: true),
        )
        ..client(
          'both',
          Day(2026, 3, 1),
          const ClientProfile(
            name: 'Both',
            country: Country.india,
            tdsNonSalary: true,
            tcs: true,
          ),
        );
      expect(b.row('c', 'in-tds-deposit', 'M2026-03').o.due, Day(2026, 4, 7));
      expect(
        b.row('both', 'in-tds-deposit', 'M2026-03').o.due,
        Day(2026, 4, 7),
      );
      expect(b.row('c', 'in-tds-deposit', 'M2026-02').o.due, Day(2026, 3, 7));
    });

    test('GSTR-9 for a year uses the turnover recorded once it is over', () {
      // Review fix: FY 2025-26 turnover of Rs 3 crore, entered in April 2026
      // as "last year's", must bring in the GSTR-9 due 31 December 2026.
      final b = BookBuilder(Day(2026, 12, 29))
        ..client('g', Day(2025, 4, 1), inMonthly)
        ..client(
          'g',
          Day(2026, 4, 1),
          const ClientProfile(
            name: 'Asha Traders',
            country: Country.india,
            gst: GstScheme.monthly,
            gstState: 'Karnataka',
            turnover: TurnoverBand.upTo5cr,
          ),
        );
      final until = Day(2027, 1, 31);
      expect(
        b.row('g', 'in-gstr9', 'Y2025', until: until).o.due,
        Day(2026, 12, 31),
      );
      expect(
        b.rows('g', until: until).where((r) => r.o.rule.id == 'in-gstr9c'),
        isEmpty,
      );
    });

    test('old forms and sections before 1 April 2026, new ones after', () {
      final b = BookBuilder(Day(2026, 5, 1))
        ..client(
          't',
          Day(2026, 3, 1),
          const ClientProfile(
            name: 'T',
            country: Country.india,
            tdsNonSalary: true,
            tdsSalary: true,
            advanceTax: AdvanceTax.instalments,
          ),
        );
      final until = Day(2026, 8, 31);
      final q4 = b.row('t', 'in-tds-return-ns', 'Q2026-01', until: until);
      expect(q4.o.form, 'Form 26Q');
      expect(q4.o.due, Day(2026, 5, 31));
      final q1 = b.row('t', 'in-tds-return-ns', 'Q2026-04', until: until);
      expect(q1.o.form, 'Form 140 (was 26Q)');
      expect(q1.o.due, Day(2026, 7, 31));
      expect(
        b.row('t', 'in-tds-return-sal', 'Q2026-04', until: until).o.form,
        'Form 138 (was 24Q)',
      );
      expect(
        b.row('t', 'in-tds-cert', 'Q2026-04', until: until).o.due,
        Day(2026, 8, 15),
      );
      // The March 2026 instalment belongs to FY 2025-26: 1961 Act.
      final mar = b.row('t', 'in-advance-tax', 'Y2025#4', until: until);
      expect(mar.o.due, Day(2026, 3, 15));
      expect(mar.o.basis, contains('1961, s.211'));
      final jun = b.row('t', 'in-advance-tax', 'Y2026#1', until: until);
      expect(jun.o.due, Day(2026, 6, 15));
      expect(jun.o.basis, contains('2025, s.408'));
    });

    test('presumptive advance tax has one date, 15 March', () {
      final b = BookBuilder(Day(2026, 4, 1))
        ..client(
          'p',
          Day(2026, 4, 1),
          const ClientProfile(
            name: 'P',
            country: Country.india,
            advanceTax: AdvanceTax.presumptive,
          ),
        );
      final dates = b
          .rows('p', until: Day(2027, 3, 31))
          .where((r) => r.o.rule.id == 'in-advance-tax')
          .map((r) => r.o.due)
          .toList();
      expect(dates, <Day>[Day(2027, 3, 15)]);
    });

    test('composition: CMP-08 on the 18th, GSTR-4 on 30 June', () {
      final b = BookBuilder(Day(2026, 4, 1))
        ..client(
          'c',
          Day(2026, 4, 1),
          const ClientProfile(
            name: 'C',
            country: Country.india,
            gst: GstScheme.composition,
          ),
        );
      final until = Day(2026, 7, 31);
      expect(
        b.row('c', 'in-cmp08', 'Q2026-04', until: until).o.due,
        Day(2026, 7, 18),
      );
      expect(
        b.row('c', 'in-gstr4', 'Y2025', until: until).o.due,
        Day(2026, 6, 30),
      );
      final cal = calendarFor(b.book, 'c', until);
      expect(cal.occurrences.where((o) => o.rule.id == 'in-gstr3b-m'), isEmpty);
      expect(cal.excluded['in-gstr3b-m'], contains('composition'));
    });

    test('GSTR-9 left out up to Rs 2 crore, with the reason shown', () {
      final b = BookBuilder(Day(2026, 12, 1))
        ..client('a', Day(2026, 12, 1), inMonthly);
      final cal = calendarFor(b.book, 'a', Day(2027, 1, 31));
      expect(cal.occurrences.where((o) => o.rule.id == 'in-gstr9'), isEmpty);
      expect(cal.excluded['in-gstr9'], contains('optional up to Rs 2 crore'));
    });

    test('AOC-4 and MGT-7 wait for the AGM date and then count from it', () {
      final b = BookBuilder(Day(2026, 12, 29))
        ..client(
          'co',
          Day(2026, 4, 1),
          const ClientProfile(
            name: 'Co',
            country: Country.india,
            inEntity: InEntity.company,
          ),
        );
      final r = b.row('co', 'in-roc-aoc4', 'Y2025');
      expect(r.standing, Standing.dateNotSet);
      expect(r.statusText, contains('AGM date'));
      expect(b.row('co', 'in-roc-agm', 'Y2025').o.due, Day(2026, 9, 30));
      b.add((s, at) => _agm(s, at, 'co', 2025, Day(2026, 9, 26)));
      expect(b.row('co', 'in-roc-aoc4', 'Y2025').o.due, Day(2026, 10, 26));
      expect(b.row('co', 'in-roc-mgt7', 'Y2025').o.due, Day(2026, 11, 25));
    });
  });

  group('Philippines', () {
    test('1601-C on the 10th, December on 15 January', () {
      final b = BookBuilder(Day(2027, 1, 2))
        ..client('ph', Day(2026, 12, 1), phEmployer);
      expect(b.row('ph', 'ph-1601c', 'M2026-12').o.due, Day(2027, 1, 15));
      // 10 February 2027 is a Wednesday.
      expect(
        b.row('ph', 'ph-1601c', 'M2027-01', until: Day(2027, 3, 1)).o.due,
        Day(2027, 2, 10),
      );
    });

    test('a BIR date on a weekend moves to Monday and says so', () {
      final b = BookBuilder(Day(2026, 10, 1))
        ..client('ph', Day(2026, 7, 1), phEmployer);
      final r = b.row('ph', 'ph-2550q', 'Q2026-07');
      // Q3 ends 30 Sep; 25 days later is Sunday 25 Oct 2026.
      expect(r.o.statutory, Day(2026, 10, 25));
      expect(r.o.due, Day(2026, 10, 26));
      expect(r.o.movedFrom, Day(2026, 10, 25));
    });

    test('a listed holiday moves the date one more day', () {
      final b = BookBuilder(Day(2026, 10, 1))
        ..client('ph', Day(2026, 7, 1), phEmployer)
        ..add((s, at) => _holiday(s, at, Day(2026, 10, 26), 'Test holiday'));
      expect(b.row('ph', 'ph-2550q', 'Q2026-07').o.due, Day(2026, 10, 27));
    });

    test('1702Q 60 days after the quarter; 1701Q on the 15th', () {
      final b = BookBuilder(Day(2026, 4, 1))
        ..client('co', Day(2026, 4, 1), phEmployer)
        ..client(
          'ind',
          Day(2026, 4, 1),
          const ClientProfile(name: 'Ind', country: Country.philippines),
        );
      final until = Day(2026, 12, 31);
      // 31 Mar + 60 days = Sat 30 May 2026 -> Mon 1 Jun.
      expect(
        b.row('co', 'ph-1702q', 'Q2026-01', until: until).o.due,
        Day(2026, 6, 1),
      );
      // Sat 15 Aug 2026 -> Mon 17 Aug (as the BIR calendar tool shows).
      expect(
        b.row('ind', 'ph-1701q', 'Q2026-04', until: until).o.due,
        Day(2026, 8, 17),
      );
      expect(
        b.row('ind', 'ph-1701q', 'Q2026-07', until: until).o.due,
        Day(2026, 11, 16),
      );
      expect(
        b.rows('ind', until: until).where((r) => r.o.slot.key == 'Q2026-10'),
        isEmpty,
        reason: 'the fourth quarter goes in the annual return',
      );
    });

    test('SSS with no due day is shown as not set, never left out', () {
      final b = BookBuilder(Day(2027, 1, 5))
        ..client('ph', Day(2026, 12, 1), phEmployer);
      final r = b.row('ph', 'ph-sss', 'M2026-12');
      expect(r.standing, Standing.dateNotSet);
      expect(r.standing.needsAction, isTrue);
      expect(
        Board(b.book, b.today, 60).attention,
        contains(predicate<DueRow>((x) => x.o.rule.id == 'ph-sss')),
      );
    });

    test('SSS day 30 is the last day in February; Pag-IBIG R-Z month end', () {
      final b = BookBuilder(Day(2027, 1, 5))
        ..client(
          'ph',
          Day(2026, 12, 1),
          const ClientProfile(
            name: 'Rizal Rice',
            country: Country.philippines,
            phEmployer: true,
            sssDueDay: 30,
            philhealthDigit: 7,
            pagibigGroup: PagibigGroup.rToZ,
          ),
        );
      final until = Day(2027, 3, 31);
      expect(
        b.row('ph', 'ph-sss', 'M2027-01', until: until).o.due,
        Day(2027, 2, 28),
      );
      expect(
        b.row('ph', 'ph-pagibig', 'M2027-01', until: until).o.due,
        Day(2027, 2, 28),
      );
      expect(
        b.row('ph', 'ph-philhealth', 'M2027-01', until: until).o.due,
        Day(2027, 2, 20),
      );
    });
  });

  group('the calendar window', () {
    test('starts at the client start day and never drops an old overdue', () {
      final b = BookBuilder(Day(2027, 6, 1))
        ..client('a', Day(2026, 12, 1), inMonthly);
      final keys = b.rows('a').map((r) => r.o.key).toSet();
      expect(keys, contains(key('a', 'in-gstr3b-m', 'M2026-11')));
      expect(keys, isNot(contains(key('a', 'in-gstr3b-m', 'M2026-10'))));
      final r = b.row('a', 'in-gstr3b-m', 'M2026-11');
      expect(r.standing, Standing.overdue);
      expect(r.days, Day(2026, 12, 20).daysUntil(Day(2027, 6, 1)));
    });

    test('a profile change applies from its day only', () {
      final b = BookBuilder(Day(2027, 1, 2))
        ..client('a', Day(2026, 12, 1), inMonthly)
        ..client(
          'a',
          Day(2027, 1, 1),
          const ClientProfile(
            name: 'Asha Traders',
            country: Country.india,
            gst: GstScheme.qrmp,
            gstState: 'Karnataka',
          ),
        );
      final until = Day(2027, 4, 30);
      expect(
        b.row('a', 'in-gstr3b-m', 'M2026-12', until: until).o.due,
        Day(2027, 1, 20),
      );
      expect(
        b.row('a', 'in-gstr3b-q', 'Q2027-01', until: until).o.due,
        Day(2027, 4, 22),
      );
      expect(
        b
            .rows('a', until: until)
            .where(
              (r) => r.o.slot.key == 'M2027-01' && r.o.rule.id == 'in-gstr3b-m',
            ),
        isEmpty,
      );
    });

    test('a change in mid-period keeps that period in the calendar', () {
      // Review fix: each period was judged by the profile on its first day,
      // so a mid-month first employee, a GST registration from today or a
      // mid-quarter move to QRMP left that period with nothing due.
      final b = BookBuilder(Day(2027, 2, 15))
        ..client(
          'ph',
          Day(2026, 12, 1),
          const ClientProfile(
            name: 'Luzon Linens',
            country: Country.philippines,
            phTaxpayer: PhTaxpayer.corporation,
          ),
        )
        ..client('ph', Day(2027, 1, 15), phEmployer)
        ..client(
          'in',
          Day(2026, 12, 1),
          const ClientProfile(name: 'New Reg', country: Country.india),
        )
        ..client('in', Day(2026, 12, 29), inMonthly)
        ..client(
          'q',
          Day(2026, 12, 1),
          const ClientProfile(
            name: 'Q Co',
            country: Country.india,
            gst: GstScheme.monthly,
            gstState: 'Goa',
          ),
        )
        ..client(
          'q',
          Day(2027, 2, 15),
          const ClientProfile(
            name: 'Q Co',
            country: Country.india,
            gst: GstScheme.qrmp,
            gstState: 'Goa',
          ),
        );
      final until = Day(2027, 5, 31);
      expect(
        b.row('ph', 'ph-1601c', 'M2027-01', until: until).o.due,
        Day(2027, 2, 10),
      );
      expect(
        b.row('ph', 'ph-sss', 'M2027-01', until: until).standing,
        Standing.dateNotSet,
      );
      expect(
        b.rows('ph', until: until).map((r) => r.o.slot.key),
        isNot(contains('M2026-12')),
      );
      expect(
        b.row('in', 'in-gstr3b-m', 'M2026-12', until: until).o.due,
        Day(2027, 1, 20),
      );
      // March 2027 is covered by the quarterly return, not left empty.
      expect(
        b.row('q', 'in-gstr3b-q', 'Q2027-01', until: until).o.due,
        Day(2027, 4, 22),
      );
    });

    test('a calendar cannot start before the rules this tool holds', () {
      final b = BookBuilder(Day(2026, 12, 29));
      final err = b.tryAdd(
        (s, at) => _profile(s, at, 'old', inMonthly, Day(2024, 4, 1)),
      );
      expect(err, contains(earliestTrackedDay.label));
    });
  });

  test('the worked example on the docs page', () {
    final b = BookBuilder(Day(2026, 12, 29))
      ..client(
        'in',
        Day(2026, 12, 1),
        const ClientProfile(
          name: 'Example Traders',
          country: Country.india,
          gst: GstScheme.monthly,
          gstState: 'Karnataka',
          tdsNonSalary: true,
        ),
      )
      ..client('ph', Day(2026, 12, 1), phEmployer);
    final until = Day(2027, 2, 28);
    String at(String c, String r, String slot) {
      final row = b.row(c, r, slot, until: until);
      return '${row.o.due!.longLabel} ${row.statusText}';
    }

    expect(
      at('in', 'in-gstr3b-m', 'M2026-11'),
      'Sun 20 Dec 2026 Overdue by 9 days',
    );
    expect(
      at('in', 'in-tds-deposit', 'M2026-11'),
      'Mon 7 Dec 2026 Overdue by 22 days',
    );
    expect(
      at('in', 'in-tds-deposit', 'M2026-12'),
      'Thu 7 Jan 2027 Due in 9 days',
    );
    expect(
      b.row('in', 'in-tds-return-ns', 'Q2026-10', until: until).o.due,
      Day(2027, 1, 31),
    );
    expect(
      b.row('in', 'in-tds-cert', 'Q2026-10', until: until).o.due,
      Day(2027, 2, 15),
    );
    expect(at('ph', 'ph-1601c', 'M2026-11'), startsWith('Thu 10 Dec 2026'));
    expect(at('ph', 'ph-0619e', 'M2026-11'), startsWith('Thu 10 Dec 2026'));
    expect(at('ph', 'ph-1601c', 'M2026-12'), startsWith('Fri 15 Jan 2027'));
    expect(at('ph', 'ph-mayor-permit', 'Y2027'), startsWith('Wed 20 Jan 2027'));
    expect(at('ph', 'ph-2550q', 'Q2026-10'), startsWith('Mon 25 Jan 2027'));
    expect(at('ph', 'ph-1601eq', 'Q2026-10'), startsWith('Mon 1 Feb 2027'));
    expect(at('ph', 'ph-1604c', 'Y2026'), startsWith('Mon 1 Feb 2027'));
    expect(
      b.row('ph', 'ph-sss', 'M2026-11', until: until).standing,
      Standing.dateNotSet,
    );
    expect(
      b.rows('ph', until: until).where((r) => r.o.rule.id == 'ph-1702q'),
      isEmpty,
      reason: 'Q3 1702Q fell due 29 Nov 2026, before the calendar start',
    );
  });

  test('every rule names a source and documents to ask for', () {
    final ids = <String>{};
    for (final r in allRules) {
      expect(ids.add(r.id), isTrue, reason: 'duplicate id ${r.id}');
      expect(r.sources, isNotEmpty, reason: r.id);
      expect(r.sources.every((s) => s.url.startsWith('https://')), isTrue);
      expect(r.documents, isNotEmpty, reason: r.id);
      // Only Philippine BIR rules move off weekends.
      expect(r.rollsToWorkingDay, r.regime == Regime.bir, reason: r.id);
    }
  });
}

ProfileSet _profile(
  int s,
  DateTime at,
  String id,
  ClientProfile p, [
  Day? from,
]) => ProfileSet(s, at, id, from ?? Day(2026, 12, 1), p);

AgmHeld _agm(int s, DateTime at, String id, int fy, Day on) =>
    AgmHeld(s, at, id, fy, on);

Holiday _holiday(int s, DateTime at, Day d, String n) => Holiday(s, at, d, n);
