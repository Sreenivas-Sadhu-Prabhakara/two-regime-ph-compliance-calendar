/// Every statutory date this tool knows, in ONE file.
///
/// Each rule says which clients it applies to, which periods it has, how its
/// due date is worked out, which form and section to print for a period, and
/// where the date came from. A rule whose source is a single secondary page,
/// or whose date the user must supply, is shown as "check current rules" until
/// the user confirms it on the Rules screen.
///
/// Dates were checked on 22 December 2026 (see the README's rules table).
/// Nothing here is earlier than [earliestTrackedDay]: older periods used rules
/// this file does not hold.
library;

import 'day.dart';
import 'profile.dart';

/// The first due date the tool will track. Before it some forms and dates
/// differed (for example GSTR-4 was due 30 April), and they are not here.
final Day earliestTrackedDay = Day(2025, 4, 1);

/// The Income-tax Act 2025 applies to amounts credited or paid from this day;
/// periods before it keep the 1961 Act's sections and forms.
final Day act2025From = Day(2026, 4, 1);

enum Regime {
  gst('GST'),
  tds('TDS / TCS'),
  incomeTax('Income tax'),
  roc('ROC / MCA'),
  bir('BIR'),
  sss('SSS'),
  philhealth('PhilHealth'),
  pagibig('Pag-IBIG'),
  lgu('LGU');

  const Regime(this.label);
  final String label;
}

enum Confidence {
  /// Confirmed by two independent checks of the law on 22 December 2026.
  checked('Checked 22 Dec 2026'),

  /// One source, or secondary guides only: check before relying on it.
  secondary('Check current rules'),

  /// The date is a value the user enters for this client.
  userSet('Set by you: check current rules');

  const Confidence(this.label);
  final String label;
}

enum Periodicity { month, quarter, half, year }

/// One period of one rule: the month, quarter, half-year or year it covers.
class Slot {
  const Slot(this.periodicity, this.start, this.end, [this.part = '']);

  final Periodicity periodicity;
  final Day start;
  final Day end;

  /// Tells apart several dates in one period (advance-tax instalments).
  final String part;

  /// Stable key, e.g. M2026-11, Q2026-10, Y2026, Y2026#2.
  String get key {
    final p = switch (periodicity) {
      Periodicity.month => 'M',
      Periodicity.quarter => 'Q',
      Periodicity.half => 'H',
      Periodicity.year => 'Y',
    };
    final s = periodicity == Periodicity.year
        ? '${start.year}'
        : '${start.year}-${start.month.toString().padLeft(2, '0')}';
    return part.isEmpty ? '$p$s' : '$p$s#$part';
  }

  /// [day] of the month after the period ends.
  Day dayAfter(int day) => Day(end.year, end.month + 1, day);

  String label(Country country) {
    final m = monthNames;
    switch (periodicity) {
      case Periodicity.month:
        return '${m[start.month - 1]} ${start.year}';
      case Periodicity.quarter:
      case Periodicity.half:
        return '${m[start.month - 1]}–${m[end.month - 1]} ${end.year}';
      case Periodicity.year:
        return country == Country.india
            ? 'FY ${start.year}-${((start.year + 1) % 100).toString().padLeft(2, '0')}'
            : 'Year ${start.year}';
    }
  }
}

/// The due date of one slot, or the reason it cannot be worked out.
class Due {
  const Due(Day this.day) : missing = null, placeAt = day;

  /// No date yet; [placeAt] is where the row sits in the calendar meanwhile:
  /// the latest the date could reasonably be.
  const Due.missing(String this.missing, this.placeAt) : day = null;

  final Day? day;
  final Day placeAt;

  /// Why the date is not known, e.g. "enter the AGM date".
  final String? missing;
}

/// Whether a rule applies to a client for one slot.
sealed class Applies {
  const Applies();
}

class Yes extends Applies {
  const Yes();
}

/// Not this slot, and nothing to say (e.g. PMT-06 in the third month).
class NotThisSlot extends Applies {
  const NotThisSlot();
}

/// Not for this client, for a reason the client screen lists.
class Excluded extends Applies {
  const Excluded(this.reason);
  final String reason;
}

class Source {
  const Source(this.title, this.url, this.read);
  final String title;
  final String url;

  /// When the source was read, as text ("22 Dec 2026").
  final String read;
}

/// Client-specific facts a due date can depend on besides the profile.
abstract class DueFacts {
  /// The day the AGM for the financial year starting in [fyStart] was held.
  Day? agmFor(int fyStart);
}

class Rule {
  const Rule({
    required this.id,
    required this.country,
    required this.regime,
    required this.title,
    required this.confidence,
    required this.periodicity,
    required this.applies,
    required this.due,
    required this.form,
    required this.basis,
    required this.dateRule,
    required this.sources,
    required this.documents,
    this.parts = const <String>[''],
    this.rollsToWorkingDay = false,
    this.turnoverOfThePeriod = false,
    this.note = '',
  });

  final String id;
  final Country country;
  final Regime regime;
  final String title;
  final Confidence confidence;
  final Periodicity periodicity;

  /// Several due dates inside one period (advance tax has four).
  final List<String> parts;
  final Applies Function(ClientProfile p, Slot s) applies;
  final Due Function(ClientProfile p, Slot s, DueFacts f) due;

  /// The form to print for a period, e.g. "Form 140 (was 26Q)".
  final String Function(Slot s) form;

  /// The section or rule to print for a period.
  final String Function(Slot s) basis;

  /// The date rule in words, for the Rules screen.
  final String dateRule;
  final List<Source> sources;

  /// What to ask the client for. This is a working list, not law: edit the
  /// message before sending it.
  final List<String> documents;

  /// BIR dates that fall on a weekend or listed holiday move to the next
  /// working day. Indian GST and TDS dates do not move.
  final bool rollsToWorkingDay;

  /// The rule turns on the period's own turnover (GSTR-9, 9C), which the
  /// profile records as "last year's" only once the period is over.
  final bool turnoverOfThePeriod;
  final String note;

  /// Every slot of this rule whose period starts in [year] (calendar year).
  List<Slot> slotsStartingIn(int year) {
    final out = <Slot>[];
    switch (periodicity) {
      case Periodicity.month:
        for (var m = 1; m <= 12; m++) {
          out.add(Slot(periodicity, Day(year, m, 1), Day.endOfMonth(year, m)));
        }
      case Periodicity.quarter:
        for (var m = 1; m <= 10; m += 3) {
          out.add(
            Slot(periodicity, Day(year, m, 1), Day.endOfMonth(year, m + 2)),
          );
        }
      case Periodicity.half:
        for (final m in const <int>[4, 10]) {
          out.add(
            Slot(periodicity, Day(year, m, 1), Day.endOfMonth(year, m + 5)),
          );
        }
      case Periodicity.year:
        final first = country == Country.india ? 4 : 1;
        for (final part in parts) {
          out.add(
            Slot(
              periodicity,
              Day(year, first, 1),
              Day(year + 1, first, 0),
              part,
            ),
          );
        }
    }
    return out;
  }
}

// ------------------------------------------------------------ sources

const _taxgst3b = Source(
  'TaxGST, November GSTR-3B due 20 December 2026',
  'https://taxgst.in/november-gstr-3b-due-20-december-2026/',
  '22 Dec 2026',
);
const _rule62 = Source(
  'CBIC, CGST Rule 62',
  'https://taxinformation.cbic.gov.in/content/html/tax_repository/gst/rules/cgst_rules/active/chapter8/rule62_v1.00.html',
  '22 Dec 2026',
);
const _rule37a = Source(
  'CBIC, CGST Rule 37A',
  'https://taxinformation.cbic.gov.in/content/html/tax_repository/gst/rules/cgst_rules/active/chapter5/rule37a_v1.00.html',
  '22 Dec 2026',
);
const _gstr9 = Source(
  'AAP Tax Law, GSTR-9 and 9C for FY 2025-26',
  'https://www.aaptaxlaw.com/gst-online/gstr-9-gstr-9c-annual-return-due-date-fy-2025-26-late-fee.html',
  '22 Dec 2026',
);
const _qrmp = Source(
  'TaxGuru, PMT-06 and the QRMP scheme, November 2026',
  'https://taxguru.in/goods-and-service-tax/november-2026-gst-pmt-06-due-25-december-qrmp-35-percent-challan-assessment-interest-controls.html',
  '22 Dec 2026',
);
const _n82 = Source(
  'TaxGuru, GSTR-3B for September 2026: 20, 22 and 24 October',
  'https://taxguru.in/?p=1089582',
  '13 Oct 2026',
);
const _gstr1q = Source(
  'ClearTax, GSTR-1 due dates (secondary)',
  'https://cleartax.in/s/gstr-1',
  '29 Dec 2026',
);
const _taxmannTds = Source(
  'Taxmann, section 393 of the Income-tax Act 2025',
  'https://www.taxmann.com/post/blog/section-393-income-tax-act-2025-tds',
  '22 Dec 2026',
);
const _taxguruTds = Source(
  'TaxGuru, 7 October 2026 TDS/TCS deposit deadline',
  'https://taxguru.in/income-tax/7-october-2026-tds-tcs-deposit-deadline-income-tax-act-2025-compliance-guide.html',
  '22 Dec 2026',
);
const _taxhealTds = Source(
  'TaxHeal, tax payments under the Income-tax Rules 2026 (Rule 218 keeps '
      'the old timelines)',
  'https://www.taxheal.com/?p=117418',
  '29 Dec 2026',
);
const _bcas = Source(
  'BCAS, TDS and TCS under the Income-tax Act 2025 vs 1961',
  'https://bcasonline.org/wp-content/uploads/2026/04/Convergence-Divergence-Provisions-Procedures-of-TDS-and-TCS-Changes-in-Income-Tax-Act-2025-vs-Income-Tax-Act-1961.pdf',
  '22 Dec 2026',
);
const _advance = Source(
  'Taxmann, advance tax under the Income-tax Act 2025',
  'https://www.taxmann.com/post/blog/advance-tax-income-tax-act-2025',
  '22 Dec 2026',
);
const _roc = Source(
  'Companies Act 2013 ss.92, 96, 137; LLP Act 2008 ss.34, 35 (as tabled by '
      'the Open MSME ROC/MCA tracker, MSME-197)',
  'https://sreenivas-sadhu-prabhakara.github.io/roc-mca-llp-filing-deadline-penalty/',
  '22 Dec 2026',
);
const _birCal = Source(
  'Aureada Law, 2026 SEC / BIR / BSP compliance calendar (one source)',
  'https://www.aureadalaw.com/post/2026-sec-bir-bsp-compliance-calendar-philippines-deadlines-requirements-and-penalties',
  '22 Dec 2026',
);
const _sss = Source(
  'SSS Circular 2024-006 (schedule; it does not settle the due date)',
  'https://www.sss.gov.ph/wp-content/uploads/2024/12/Cir-2024-006-Employers-scaled.jpg',
  '22 Dec 2026',
);
const _remit = Source(
  'SweldoPH, payroll remittance deadlines 2026 (secondary guide)',
  'https://sweldoph.com/guides/payroll-remittance-deadlines-2026',
  '22 Dec 2026',
);
const _permit = Source(
  'Aureada Law, 2026 business permit renewal guide',
  'https://www.aureadalaw.com/post/2026-business-permit-renewal-guide-philippines',
  '22 Dec 2026',
);

// ------------------------------------------------------------ helpers

const _yes = Yes();
const _skip = NotThisSlot();

bool _old(Slot s) => s.start.isBefore(act2025From);

/// 2550Q / 2551Q: 25 days after the quarter ends.
Due _dayAfterQuarter25(ClientProfile p, Slot s, DueFacts f) =>
    Due(s.end.addDays(25));

int _monthOfQuarter(Slot s) => (s.start.month - 1) % 3 + 1;

Applies _gstRegular(ClientProfile p) =>
    p.gst == GstScheme.monthly || p.gst == GstScheme.qrmp
    ? _yes
    : Excluded(
        p.gst == GstScheme.none
            ? 'not registered for GST'
            : 'composition taxpayer (CMP-08 and GSTR-4 instead)',
      );

// ------------------------------------------------------------ the rules

final List<Rule> allRules = <Rule>[
  // ================================ India: GST
  Rule(
    id: 'in-gstr1-m',
    country: Country.india,
    regime: Regime.gst,
    title: 'GSTR-1 (monthly)',
    confidence: Confidence.checked,
    periodicity: Periodicity.month,
    applies: (p, s) => p.gst == GstScheme.monthly
        ? _yes
        : p.gst == GstScheme.qrmp
        ? const Excluded('files GSTR-1 quarterly (QRMP)')
        : _gstRegular(p),
    due: (p, s, f) => Due(s.dayAfter(11)),
    form: (s) => 'GSTR-1',
    basis: (s) => 'CGST Rule 59',
    dateRule:
        '11th of the next month. Does not move for Sundays unless an '
        'extension is notified.',
    sources: const <Source>[_taxgst3b],
    documents: const <String>[
      'Sales invoices for the month',
      'Credit and debit notes issued',
      'Export invoices and shipping bills, if any',
    ],
  ),
  Rule(
    id: 'in-gstr1-q',
    country: Country.india,
    regime: Regime.gst,
    title: 'GSTR-1 (quarterly, QRMP)',
    confidence: Confidence.secondary,
    periodicity: Periodicity.quarter,
    applies: (p, s) => p.gst == GstScheme.qrmp
        ? _yes
        : Excluded('not a QRMP filer (${p.gst.label})'),
    due: (p, s, f) => Due(s.dayAfter(13)),
    form: (s) => 'GSTR-1 (quarterly)',
    basis: (s) => 'CGST Rule 59 (QRMP)',
    dateRule:
        '13th of the month after the quarter. The optional IFF for '
        'months 1 and 2 also closes on the 13th.',
    sources: const <Source>[_gstr1q],
    documents: const <String>[
      'Sales invoices for the quarter',
      'Credit and debit notes issued',
    ],
  ),
  Rule(
    id: 'in-gstr3b-m',
    country: Country.india,
    regime: Regime.gst,
    title: 'GSTR-3B (monthly)',
    confidence: Confidence.checked,
    periodicity: Periodicity.month,
    applies: (p, s) => p.gst == GstScheme.monthly
        ? _yes
        : p.gst == GstScheme.qrmp
        ? const Excluded('files GSTR-3B quarterly (QRMP)')
        : _gstRegular(p),
    due: (p, s, f) => Due(s.dayAfter(20)),
    form: (s) => 'GSTR-3B',
    basis: (s) => 'CGST Rule 61',
    dateRule:
        '20th of the next month. Does not move for Sundays unless an '
        'extension is notified.',
    sources: const <Source>[_taxgst3b],
    documents: const <String>[
      'Purchase invoices for the month',
      'GSTR-2B reconciliation queries answered',
      'Bank statement for tax payment',
    ],
  ),
  Rule(
    id: 'in-gstr3b-q',
    country: Country.india,
    regime: Regime.gst,
    title: 'GSTR-3B (quarterly, QRMP)',
    confidence: Confidence.checked,
    periodicity: Periodicity.quarter,
    applies: (p, s) => p.gst == GstScheme.qrmp
        ? _yes
        : Excluded('not a QRMP filer (${p.gst.label})'),
    due: (p, s, f) {
      final d = quarterly3bDay(p.gstState);
      return d == null
          ? Due.missing(
              'choose the client\'s GST State (22nd or 24th)',
              s.dayAfter(24),
            )
          : Due(s.dayAfter(d));
    },
    form: (s) => 'GSTR-3B (quarterly)',
    basis: (s) => 'CGST Rule 61(1)(ii), Notification 82/2020-CT',
    dateRule:
        '22nd or 24th of the month after the quarter, by the client\'s '
        'State.',
    sources: const <Source>[_taxgst3b, _n82],
    documents: const <String>[
      'Purchase invoices for the quarter',
      'GSTR-2B reconciliation queries answered',
    ],
  ),
  Rule(
    id: 'in-pmt06',
    country: Country.india,
    regime: Regime.gst,
    title: 'GST PMT-06 (QRMP monthly payment)',
    confidence: Confidence.checked,
    periodicity: Periodicity.month,
    applies: (p, s) => p.gst != GstScheme.qrmp
        ? const Excluded('not a QRMP filer')
        : _monthOfQuarter(s) == 3
        ? _skip
        : _yes,
    due: (p, s, f) => Due(s.dayAfter(25)),
    form: (s) => 'PMT-06',
    basis: (s) => 'CGST Rule 61(3), Rule 61A',
    dateRule:
        '25th of the next month, for months 1 and 2 of each quarter. '
        'Month 3 is paid with the quarterly GSTR-3B.',
    sources: const <Source>[_qrmp],
    documents: const <String>[
      'Sales and purchase figures for the month (self-assessment), or '
          'approval to pay the fixed sum',
    ],
  ),
  Rule(
    id: 'in-cmp08',
    country: Country.india,
    regime: Regime.gst,
    title: 'CMP-08 (composition)',
    confidence: Confidence.checked,
    periodicity: Periodicity.quarter,
    applies: (p, s) => p.gst == GstScheme.composition
        ? _yes
        : const Excluded('not a composition taxpayer'),
    due: (p, s, f) => Due(s.dayAfter(18)),
    form: (s) => 'CMP-08',
    basis: (s) => 'CGST Rule 62',
    dateRule: '18th of the month after the quarter.',
    sources: const <Source>[_rule62],
    documents: const <String>['Turnover for the quarter', 'Purchase bills'],
  ),
  Rule(
    id: 'in-gstr4',
    country: Country.india,
    regime: Regime.gst,
    title: 'GSTR-4 (composition, yearly)',
    confidence: Confidence.checked,
    periodicity: Periodicity.year,
    applies: (p, s) => p.gst == GstScheme.composition
        ? _yes
        : const Excluded('not a composition taxpayer'),
    due: (p, s, f) => Due(Day(s.end.year, 6, 30)),
    form: (s) => 'GSTR-4',
    basis: (s) => 'CGST Rule 62',
    dateRule: '30 June after the financial year (from FY 2024-25).',
    sources: const <Source>[_rule62],
    documents: const <String>['Yearly purchase register', 'Turnover summary'],
  ),
  Rule(
    id: 'in-gstr9',
    country: Country.india,
    regime: Regime.gst,
    title: 'GSTR-9 annual return',
    confidence: Confidence.secondary,
    periodicity: Periodicity.year,
    turnoverOfThePeriod: true,
    applies: (p, s) {
      final r = _gstRegular(p);
      if (r is! Yes) return r;
      return p.turnover == TurnoverBand.upTo2cr
          ? const Excluded('GSTR-9 is optional up to Rs 2 crore turnover')
          : _yes;
    },
    due: (p, s, f) => Due(Day(s.end.year, 12, 31)),
    form: (s) => 'GSTR-9',
    basis: (s) => 'CGST section 44, Rule 80',
    dateRule:
        '31 December after the financial year. Optional for turnover '
        'up to Rs 2 crore.',
    sources: const <Source>[_gstr9],
    documents: const <String>[
      'Audited or final books for the year',
      'HSN-wise summary of sales',
    ],
  ),
  Rule(
    id: 'in-gstr9c',
    country: Country.india,
    regime: Regime.gst,
    title: 'GSTR-9C reconciliation statement',
    confidence: Confidence.secondary,
    periodicity: Periodicity.year,
    turnoverOfThePeriod: true,
    applies: (p, s) {
      final r = _gstRegular(p);
      if (r is! Yes) return r;
      return p.turnover == TurnoverBand.above5cr
          ? _yes
          : const Excluded('GSTR-9C is needed only above Rs 5 crore');
    },
    due: (p, s, f) => Due(Day(s.end.year, 12, 31)),
    form: (s) => 'GSTR-9C',
    basis: (s) => 'CGST section 44, Rule 80(3)',
    dateRule: '31 December after the financial year, above Rs 5 crore.',
    sources: const <Source>[_gstr9],
    documents: const <String>['Audited financial statements'],
  ),
  Rule(
    id: 'in-37a-check',
    country: Country.india,
    regime: Regime.gst,
    title: 'Rule 37A: check suppliers filed GSTR-3B',
    confidence: Confidence.checked,
    periodicity: Periodicity.year,
    applies: (p, s) => _gstRegular(p),
    due: (p, s, f) => Due(Day(s.end.year, 9, 30)),
    form: (s) => 'Supplier GSTR-3B check',
    basis: (s) => 'CGST Rule 37A',
    dateRule:
        '30 September after the financial year: credit from suppliers '
        'who have not filed GSTR-3B by then must be reversed.',
    sources: const <Source>[_rule37a],
    documents: const <String>['Supplier list with GSTINs for the year'],
  ),
  Rule(
    id: 'in-itc-cutoff',
    country: Country.india,
    regime: Regime.gst,
    title: 'Last day for the year\'s input tax credit; Rule 37A reversal',
    confidence: Confidence.checked,
    periodicity: Periodicity.year,
    applies: (p, s) => _gstRegular(p),
    due: (p, s, f) => Due(Day(s.end.year, 11, 30)),
    form: (s) => 'GSTR-3B (credit claims and Rule 37A reversals)',
    basis: (s) => 'CGST section 16(4); Rule 37A',
    dateRule:
        '30 November after the financial year, or the GSTR-9 filing '
        'date if earlier. Keep Rule 37A reversals apart from Rule 37 ones.',
    note:
        'If GSTR-9 is filed before 30 November, that earlier date is the '
        'credit cut-off.',
    sources: const <Source>[_rule37a, _taxgst3b],
    documents: const <String>['Missing purchase invoices for the year'],
  ),

  // ================================ India: TDS / TCS
  Rule(
    id: 'in-tds-deposit',
    country: Country.india,
    regime: Regime.tds,
    title: 'TDS / TCS deposit',
    confidence: Confidence.checked,
    periodicity: Periodicity.month,
    applies: (p, s) => p.tdsNonSalary || p.tdsSalary || p.tcs
        ? _yes
        : const Excluded('does not deduct or collect tax'),
    // TCS collected in March is due 7 April, not 30 April (Rule 37CA of the
    // 1962 Rules); a client that collects TCS gets the earlier date.
    due: (p, s, f) => Due(
      s.start.month == 3 && !p.tcs ? Day(s.start.year, 4, 30) : s.dayAfter(7),
    ),
    form: (s) => _old(s) ? 'Challan ITNS 281' : 'TDS/TCS challan',
    basis: (s) => _old(s)
        ? 'Income-tax Rules 1962, Rules 30 and 37CA (Act of 1961)'
        : 'Income-tax Rules 2026, Rule 218',
    dateRule:
        '7th of the next month; 30 April for TDS deducted in March. TCS '
        'collected in March is due 7 April, so a client that collects TCS '
        'is shown 7 April for March.',
    note:
        'TCS for March: 7 April under Rule 37CA of the 1962 Rules. Sources '
        'differ on whether the 2026 Rules move it to 30 April; the earlier '
        'date is shown. Check current rules.',
    sources: const <Source>[_taxguruTds, _taxhealTds],
    documents: const <String>[
      'Payments made in the month with payee PAN',
      'Salary register, if salary TDS',
    ],
  ),
  Rule(
    id: 'in-tds-return-ns',
    country: Country.india,
    regime: Regime.tds,
    title: 'TDS return, non-salary',
    confidence: Confidence.checked,
    periodicity: Periodicity.quarter,
    applies: (p, s) =>
        p.tdsNonSalary ? _yes : const Excluded('no non-salary TDS'),
    due: (p, s, f) => Due(_tdsReturnDue(s)),
    form: (s) => _old(s) ? 'Form 26Q' : 'Form 140 (was 26Q)',
    basis: (s) => _old(s)
        ? 'Income-tax Act 1961, s.200(3)'
        : 'Income-tax Rules 2026, Rule 218',
    dateRule: '31 July, 31 October, 31 January, 31 May.',
    sources: const <Source>[_taxmannTds, _bcas],
    documents: const <String>[
      'Payee PANs and amounts for the quarter',
      'Challan numbers for deposits',
      'Lower-deduction certificates received',
    ],
  ),
  Rule(
    id: 'in-tds-return-sal',
    country: Country.india,
    regime: Regime.tds,
    title: 'TDS return, salary',
    confidence: Confidence.checked,
    periodicity: Periodicity.quarter,
    applies: (p, s) => p.tdsSalary ? _yes : const Excluded('no salary TDS'),
    due: (p, s, f) => Due(_tdsReturnDue(s)),
    form: (s) => _old(s) ? 'Form 24Q' : 'Form 138 (was 24Q)',
    basis: (s) => _old(s)
        ? 'Income-tax Act 1961, s.200(3)'
        : 'Income-tax Rules 2026, Rule 218',
    dateRule: '31 July, 31 October, 31 January, 31 May.',
    sources: const <Source>[_taxmannTds, _bcas],
    documents: const <String>[
      'Salary register for the quarter',
      'Employee tax declarations and proofs',
    ],
  ),
  Rule(
    id: 'in-tcs-return',
    country: Country.india,
    regime: Regime.tds,
    title: 'TCS return',
    confidence: Confidence.secondary,
    periodicity: Periodicity.quarter,
    applies: (p, s) => p.tcs ? _yes : const Excluded('does not collect TCS'),
    // Before April 2026 TCS returns were due on the 15th of the month after
    // the quarter (15 May for Q4); from April 2026 on the TDS dates.
    due: (p, s, f) => Due(
      !_old(s)
          ? _tdsReturnDue(s)
          : s.start.month == 1
          ? Day(s.start.year, 5, 15)
          : s.dayAfter(15),
    ),
    form: (s) => _old(s) ? 'Form 27EQ' : 'Form 143 (was 27EQ)',
    basis: (s) => _old(s)
        ? 'Income-tax Rules 1962, Rule 31AA'
        : 'Income-tax Rules 2026, Rule 218',
    dateRule:
        'From April 2026: 31 July, 31 October, 31 January, 31 May. '
        'Earlier quarters: 15th of the month after the quarter (not checked '
        'on 22 Dec 2026).',
    sources: const <Source>[_bcas],
    documents: const <String>['Collections with buyer PANs for the quarter'],
  ),
  Rule(
    id: 'in-tds-cert',
    country: Country.india,
    regime: Regime.tds,
    title: 'TDS certificates, non-salary',
    confidence: Confidence.checked,
    periodicity: Periodicity.quarter,
    applies: (p, s) =>
        p.tdsNonSalary ? _yes : const Excluded('no non-salary TDS'),
    due: (p, s, f) => Due(_tdsReturnDue(s).addDays(15)),
    form: (s) => _old(s) ? 'Form 16A' : 'Form 131 (was 16A)',
    basis: (s) =>
        _old(s) ? 'Income-tax Rules 1962, Rule 31' : 'Income-tax Rules 2026',
    dateRule:
        '15 August, 15 November, 15 February, 15 June (15 days after '
        'the return).',
    sources: const <Source>[_taxmannTds],
    documents: const <String>['Payee e-mail addresses for certificates'],
  ),

  // ================================ India: income tax
  Rule(
    id: 'in-advance-tax',
    country: Country.india,
    regime: Regime.incomeTax,
    title: 'Advance tax instalment',
    confidence: Confidence.checked,
    periodicity: Periodicity.year,
    parts: const <String>['1', '2', '3', '4'],
    applies: (p, s) {
      if (p.advanceTax == AdvanceTax.none) {
        return const Excluded('advance tax not tracked for this client');
      }
      if (p.advanceTax == AdvanceTax.presumptive && s.part != '4') {
        return _skip;
      }
      return _yes;
    },
    due: (p, s, f) {
      final y = s.start.year;
      return Due(switch (s.part) {
        '1' => Day(y, 6, 15),
        '2' => Day(y, 9, 15),
        '3' => Day(y, 12, 15),
        _ => Day(y + 1, 3, 15),
      });
    },
    form: (s) => switch (s.part) {
      '1' => 'Advance tax: 15% by 15 June',
      '2' => 'Advance tax: 45% by 15 September',
      '3' => 'Advance tax: 75% by 15 December',
      _ => 'Advance tax: 100% by 15 March',
    },
    basis: (s) =>
        _old(s) ? 'Income-tax Act 1961, s.211' : 'Income-tax Act 2025, s.408',
    dateRule:
        '15 June, 15 September, 15 December, 15 March (cumulative 15%, '
        '45%, 75%, 100%); presumptive taxpayers pay all by 15 March. Due if '
        'the year\'s tax after TDS and TCS is Rs 10,000 or more.',
    sources: const <Source>[_advance],
    documents: const <String>[
      'Income and expenses to date',
      'TDS already suffered (Form 26AS / AIS)',
    ],
  ),

  // ================================ India: ROC / MCA
  Rule(
    id: 'in-roc-agm',
    country: Country.india,
    regime: Regime.roc,
    title: 'Annual general meeting',
    confidence: Confidence.secondary,
    periodicity: Periodicity.year,
    applies: (p, s) =>
        p.inEntity == InEntity.company ? _yes : const Excluded('not a company'),
    due: (p, s, f) => Due(Day(s.end.year, 9, 30)),
    form: (s) => 'AGM',
    basis: (s) => 'Companies Act 2013, s.96',
    dateRule:
        'Within 6 months of the financial year end (30 September). A '
        'first AGM may be held within 9 months: set an extension.',
    sources: const <Source>[_roc],
    documents: const <String>['Draft financial statements', 'Auditor report'],
  ),
  Rule(
    id: 'in-roc-aoc4',
    country: Country.india,
    regime: Regime.roc,
    title: 'AOC-4 financial statements',
    confidence: Confidence.secondary,
    periodicity: Periodicity.year,
    applies: (p, s) =>
        p.inEntity == InEntity.company ? _yes : const Excluded('not a company'),
    due: (p, s, f) {
      final agm = f.agmFor(s.start.year);
      return agm == null
          ? Due.missing(
              'enter the AGM date: AOC-4 is due 30 days after it',
              Day(s.end.year, 10, 30),
            )
          : Due(agm.addDays(30));
    },
    form: (s) => 'AOC-4',
    basis: (s) => 'Companies Act 2013, s.137',
    dateRule: '30 days from the AGM.',
    sources: const <Source>[_roc],
    documents: const <String>['Signed financial statements', 'Board report'],
  ),
  Rule(
    id: 'in-roc-mgt7',
    country: Country.india,
    regime: Regime.roc,
    title: 'MGT-7 / MGT-7A annual return',
    confidence: Confidence.secondary,
    periodicity: Periodicity.year,
    applies: (p, s) =>
        p.inEntity == InEntity.company ? _yes : const Excluded('not a company'),
    due: (p, s, f) {
      final agm = f.agmFor(s.start.year);
      return agm == null
          ? Due.missing(
              'enter the AGM date: MGT-7 is due 60 days after it',
              Day(s.end.year, 11, 29),
            )
          : Due(agm.addDays(60));
    },
    form: (s) => 'MGT-7 / MGT-7A',
    basis: (s) => 'Companies Act 2013, s.92(4)',
    dateRule:
        '60 days from the AGM (or from the date it should have been '
        'held).',
    sources: const <Source>[_roc],
    documents: const <String>[
      'Shareholding as at year end',
      'Directors and KMP changes',
    ],
  ),
  Rule(
    id: 'in-roc-dpt3',
    country: Country.india,
    regime: Regime.roc,
    title: 'DPT-3 return of deposits',
    confidence: Confidence.secondary,
    periodicity: Periodicity.year,
    applies: (p, s) =>
        p.inEntity == InEntity.company ? _yes : const Excluded('not a company'),
    due: (p, s, f) => Due(Day(s.end.year, 6, 30)),
    form: (s) => 'DPT-3',
    basis: (s) => 'Companies (Acceptance of Deposits) Rules 2014, Rule 16',
    dateRule: '30 June, position as at 31 March.',
    sources: const <Source>[_roc],
    documents: const <String>['Loans and deposits outstanding at 31 March'],
  ),
  Rule(
    id: 'in-roc-msme1',
    country: Country.india,
    regime: Regime.roc,
    title: 'MSME-1 half-yearly return',
    confidence: Confidence.secondary,
    periodicity: Periodicity.half,
    applies: (p, s) => p.inEntity != InEntity.company
        ? const Excluded('not a company')
        : p.msme1
        ? _yes
        : const Excluded('no dues to micro or small suppliers over 45 days'),
    due: (p, s, f) => Due(
      s.start.month == 4 ? Day(s.start.year, 10, 31) : Day(s.end.year, 4, 30),
    ),
    form: (s) => 'MSME-1',
    basis: (s) => 'Specified Companies Order 2019 under s.405',
    dateRule: '31 October (April–September) and 30 April (October–March).',
    sources: const <Source>[_roc],
    documents: const <String>[
      'Unpaid micro and small supplier bills over 45 '
          'days',
    ],
  ),
  Rule(
    id: 'in-llp-11',
    country: Country.india,
    regime: Regime.roc,
    title: 'LLP Form 11 annual return',
    confidence: Confidence.secondary,
    periodicity: Periodicity.year,
    applies: (p, s) =>
        p.inEntity == InEntity.llp ? _yes : const Excluded('not an LLP'),
    due: (p, s, f) => Due(Day(s.end.year, 5, 30)),
    form: (s) => 'LLP Form 11',
    basis: (s) => 'LLP Act 2008, s.35; LLP Rules 2009, Rule 25',
    dateRule: '30 May (60 days from the year end).',
    sources: const <Source>[_roc],
    documents: const <String>['Partner details and contributions'],
  ),
  Rule(
    id: 'in-llp-8',
    country: Country.india,
    regime: Regime.roc,
    title: 'LLP Form 8 statement of account',
    confidence: Confidence.secondary,
    periodicity: Periodicity.year,
    applies: (p, s) =>
        p.inEntity == InEntity.llp ? _yes : const Excluded('not an LLP'),
    due: (p, s, f) => Due(Day(s.end.year, 10, 30)),
    form: (s) => 'LLP Form 8',
    basis: (s) => 'LLP Act 2008, s.34; LLP Rules 2009, Rule 24',
    dateRule: '30 October (30 days after six months from the year end).',
    sources: const <Source>[_roc],
    documents: const <String>['Signed statement of account and solvency'],
  ),

  // ================================ Philippines: BIR
  Rule(
    id: 'ph-1601c',
    country: Country.philippines,
    regime: Regime.bir,
    title: '1601-C withholding on compensation',
    confidence: Confidence.secondary,
    periodicity: Periodicity.month,
    rollsToWorkingDay: true,
    applies: (p, s) =>
        p.phEmployer ? _yes : const Excluded('no employees on payroll'),
    due: (p, s, f) =>
        Due(s.start.month == 12 ? s.dayAfter(15) : s.dayAfter(10)),
    form: (s) => 'BIR Form 1601-C',
    basis: (s) => 'NIRC s.81; RR 2-98 as amended',
    dateRule:
        '10th of the next month; December on 15 January. Moves to the '
        'next working day.',
    sources: const <Source>[_birCal],
    documents: const <String>['Payroll register for the month'],
  ),
  Rule(
    id: 'ph-1604c',
    country: Country.philippines,
    regime: Regime.bir,
    title: '1604-C annual information return',
    confidence: Confidence.secondary,
    periodicity: Periodicity.year,
    rollsToWorkingDay: true,
    applies: (p, s) =>
        p.phEmployer ? _yes : const Excluded('no employees on payroll'),
    due: (p, s, f) => Due(Day(s.end.year + 1, 1, 31)),
    form: (s) => 'BIR Form 1604-C (with alphalist)',
    basis: (s) => 'RR 2-98 as amended by RR 11-2018',
    dateRule: '31 January after the year. Moves to the next working day.',
    sources: const <Source>[_birCal],
    documents: const <String>[
      'Year-end payroll summary per employee',
      'Signed Forms 2316',
    ],
  ),
  Rule(
    id: 'ph-0619e',
    country: Country.philippines,
    regime: Regime.bir,
    title: '0619-E expanded withholding remittance',
    confidence: Confidence.secondary,
    periodicity: Periodicity.month,
    rollsToWorkingDay: true,
    applies: (p, s) => !p.phExpandedWithholding
        ? const Excluded('not an expanded-withholding agent')
        : _monthOfQuarter(s) == 3
        ? _skip
        : _yes,
    due: (p, s, f) => Due(s.dayAfter(10)),
    form: (s) => 'BIR Form 0619-E',
    basis: (s) => 'RR 2-98 as amended by RR 11-2018',
    dateRule:
        '10th of the next month, for months 1 and 2 of each quarter. '
        'Moves to the next working day.',
    sources: const <Source>[_birCal],
    documents: const <String>[
      'Supplier payments with withholding for the '
          'month',
    ],
  ),
  Rule(
    id: 'ph-1601eq',
    country: Country.philippines,
    regime: Regime.bir,
    title: '1601-EQ quarterly expanded withholding (with QAP)',
    confidence: Confidence.secondary,
    periodicity: Periodicity.quarter,
    rollsToWorkingDay: true,
    applies: (p, s) => p.phExpandedWithholding
        ? _yes
        : const Excluded('not an expanded-withholding agent'),
    due: (p, s, f) => Due(Day.endOfMonth(s.end.year, s.end.month + 1)),
    form: (s) => 'BIR Form 1601-EQ',
    basis: (s) => 'NIRC s.58 as amended by RA 10963',
    dateRule:
        'Last day of the month after the quarter. Moves to the next '
        'working day.',
    sources: const <Source>[_birCal],
    documents: const <String>[
      'Supplier TINs and amounts withheld for the quarter',
      'Copies of Forms 2307 issued',
    ],
  ),
  Rule(
    id: 'ph-1604e',
    country: Country.philippines,
    regime: Regime.bir,
    title: '1604-E annual information return',
    confidence: Confidence.secondary,
    periodicity: Periodicity.year,
    rollsToWorkingDay: true,
    applies: (p, s) => p.phExpandedWithholding
        ? _yes
        : const Excluded('not an expanded-withholding agent'),
    due: (p, s, f) => Due(Day(s.end.year + 1, 3, 1)),
    form: (s) => 'BIR Form 1604-E',
    basis: (s) => 'RR 2-98 as amended by RR 11-2018',
    dateRule: '1 March after the year. Moves to the next working day.',
    sources: const <Source>[_birCal],
    documents: const <String>['Year\'s list of payees subject to withholding'],
  ),
  Rule(
    id: 'ph-2550q',
    country: Country.philippines,
    regime: Regime.bir,
    title: '2550Q quarterly VAT',
    confidence: Confidence.secondary,
    periodicity: Periodicity.quarter,
    rollsToWorkingDay: true,
    applies: (p, s) => p.phBusinessTax == PhBusinessTax.vat
        ? _yes
        : const Excluded('not VAT-registered'),
    due: _dayAfterQuarter25,
    form: (s) => 'BIR Form 2550Q',
    basis: (s) => 'NIRC s.114 as amended by RA 10963',
    dateRule:
        '25 days after the quarter ends. Monthly 2550M is no longer '
        'filed. Moves to the next working day.',
    sources: const <Source>[_birCal],
    documents: const <String>[
      'Sales invoices for the quarter',
      'Purchase invoices with input VAT',
      'Forms 2307 received',
    ],
  ),
  Rule(
    id: 'ph-2551q',
    country: Country.philippines,
    regime: Regime.bir,
    title: '2551Q quarterly percentage tax',
    confidence: Confidence.secondary,
    periodicity: Periodicity.quarter,
    rollsToWorkingDay: true,
    applies: (p, s) => switch (p.phBusinessTax) {
      PhBusinessTax.percentage => _yes,
      PhBusinessTax.eightPercent => const Excluded(
        'on the 8% option: no percentage tax return',
      ),
      _ => const Excluded('not a percentage-tax payer'),
    },
    due: _dayAfterQuarter25,
    form: (s) => 'BIR Form 2551Q',
    basis: (s) => 'NIRC s.128 as amended by RA 10963',
    dateRule: '25 days after the quarter ends. Moves to the next working day.',
    sources: const <Source>[_birCal],
    documents: const <String>['Sales invoices for the quarter'],
  ),
  Rule(
    id: 'ph-1701q',
    country: Country.philippines,
    regime: Regime.bir,
    title: '1701Q quarterly income tax (individual)',
    confidence: Confidence.secondary,
    periodicity: Periodicity.quarter,
    rollsToWorkingDay: true,
    applies: (p, s) => p.phTaxpayer != PhTaxpayer.individual
        ? const Excluded('not an individual')
        : s.start.month == 10
        ? _skip
        : _yes,
    due: (p, s, f) => Due(Day(s.end.year, s.end.month + 2, 15)),
    form: (s) => 'BIR Form 1701Q',
    basis: (s) => 'NIRC s.74 as amended by RA 10963',
    dateRule: '15 May, 15 August, 15 November. Moves to the next working day.',
    sources: const <Source>[_birCal],
    documents: const <String>[
      'Sales and expenses for the quarter',
      'Forms 2307 received',
    ],
  ),
  Rule(
    id: 'ph-1701',
    country: Country.philippines,
    regime: Regime.bir,
    title: '1701 / 1701A annual income tax (individual)',
    confidence: Confidence.secondary,
    periodicity: Periodicity.year,
    rollsToWorkingDay: true,
    applies: (p, s) => p.phTaxpayer == PhTaxpayer.individual
        ? _yes
        : const Excluded('not an individual'),
    due: (p, s, f) => Due(Day(s.end.year + 1, 4, 15)),
    form: (s) => 'BIR Form 1701 or 1701A',
    basis: (s) => 'NIRC s.51',
    dateRule: '15 April after the year. Moves to the next working day.',
    sources: const <Source>[_birCal],
    documents: const <String>[
      'Year\'s books or summary of sales and expenses',
      'All Forms 2307 received',
    ],
  ),
  Rule(
    id: 'ph-1702q',
    country: Country.philippines,
    regime: Regime.bir,
    title: '1702Q quarterly income tax (corporation)',
    confidence: Confidence.secondary,
    periodicity: Periodicity.quarter,
    rollsToWorkingDay: true,
    applies: (p, s) => p.phTaxpayer != PhTaxpayer.corporation
        ? const Excluded('not a corporation')
        : s.start.month == 10
        ? _skip
        : _yes,
    due: (p, s, f) => Due(s.end.addDays(60)),
    form: (s) => 'BIR Form 1702Q',
    basis: (s) => 'NIRC s.75 and s.77',
    dateRule:
        'Within 60 days after each of the first three quarters '
        '(calendar year). Moves to the next working day.',
    sources: const <Source>[_birCal],
    documents: const <String>[
      'Quarter\'s trial balance',
      'Forms 2307 received',
    ],
  ),
  Rule(
    id: 'ph-1702',
    country: Country.philippines,
    regime: Regime.bir,
    title: '1702 annual income tax (corporation)',
    confidence: Confidence.secondary,
    periodicity: Periodicity.year,
    rollsToWorkingDay: true,
    applies: (p, s) => p.phTaxpayer == PhTaxpayer.corporation
        ? _yes
        : const Excluded('not a corporation'),
    due: (p, s, f) => Due(Day(s.end.year + 1, 4, 15)),
    form: (s) => 'BIR Form 1702-RT / EX / MX',
    basis: (s) => 'NIRC s.77',
    dateRule:
        '15 April after a calendar year. Fiscal years are not '
        'supported. Moves to the next working day.',
    sources: const <Source>[_birCal],
    documents: const <String>[
      'Audited financial statements',
      'All Forms 2307 received',
    ],
  ),

  // ================================ Philippines: SSS, PhilHealth, Pag-IBIG
  Rule(
    id: 'ph-sss',
    country: Country.philippines,
    regime: Regime.sss,
    title: 'SSS contributions',
    confidence: Confidence.userSet,
    periodicity: Periodicity.month,
    applies: (p, s) =>
        p.phEmployer ? _yes : const Excluded('no employees on payroll'),
    due: (p, s, f) {
      final d = p.sssDueDay;
      if (d == null) {
        return Due.missing(
          'set the SSS due day: sources disagree, so the tool does not guess',
          Day.endOfMonth(s.end.year, s.end.month + 1),
        );
      }
      final last = Day.endOfMonth(s.end.year, s.end.month + 1).day;
      return Due(s.dayAfter(d > last ? last : d));
    },
    form: (s) => 'SSS contribution payment (R-5 / PRN)',
    basis: (s) => 'RA 11199; SSS Circular 2024-006 (rates)',
    dateRule: 'The day of the following month you set for this client.',
    sources: const <Source>[_sss, _remit],
    documents: const <String>[
      'Payroll for the month with SSS numbers',
      'New hires and separations',
    ],
  ),
  Rule(
    id: 'ph-philhealth',
    country: Country.philippines,
    regime: Regime.philhealth,
    title: 'PhilHealth premiums',
    confidence: Confidence.secondary,
    periodicity: Periodicity.month,
    applies: (p, s) =>
        p.phEmployer ? _yes : const Excluded('no employees on payroll'),
    due: (p, s, f) {
      final d = p.philhealthDigit;
      if (d == null) {
        return Due.missing(
          'enter the last digit of the PhilHealth employer number',
          Day.endOfMonth(s.end.year, s.end.month + 1),
        );
      }
      return Due(s.dayAfter(d <= 4 ? 15 : 20));
    },
    form: (s) => 'PhilHealth premium remittance',
    basis: (s) => 'RA 11223 (UHC Act)',
    dateRule:
        'Following month: employer number ending 0-4 pays 11th to 15th, '
        '5-9 pays 16th to 20th. The last day of the window is shown.',
    sources: const <Source>[_remit],
    documents: const <String>['Payroll for the month with PhilHealth numbers'],
  ),
  Rule(
    id: 'ph-pagibig',
    country: Country.philippines,
    regime: Regime.pagibig,
    title: 'Pag-IBIG contributions',
    confidence: Confidence.secondary,
    periodicity: Periodicity.month,
    applies: (p, s) =>
        p.phEmployer ? _yes : const Excluded('no employees on payroll'),
    due: (p, s, f) {
      final g = p.pagibigGroup;
      if (g == null) {
        return Due.missing(
          'choose the Pag-IBIG window (first letter of the employer name)',
          Day.endOfMonth(s.end.year, s.end.month + 1),
        );
      }
      final last = Day.endOfMonth(s.end.year, s.end.month + 1).day;
      return Due(s.dayAfter(g.lastDay > last ? last : g.lastDay));
    },
    form: (s) => 'Pag-IBIG (HDMF) remittance',
    basis: (s) => 'HDMF Circular 460 (contribution base)',
    dateRule:
        'Following month, by the first letter of the employer name: '
        'A-D 10th-14th, E-L 15th-19th, M-Q 20th-24th, R-Z and numerals 25th '
        'to month end. The last day of the window is shown.',
    sources: const <Source>[_remit],
    documents: const <String>[
      'Payroll for the month with Pag-IBIG MID '
          'numbers',
    ],
  ),

  // ================================ Philippines: LGU
  Rule(
    id: 'ph-mayor-permit',
    country: Country.philippines,
    regime: Regime.lgu,
    title: 'Mayor\'s (business) permit renewal',
    confidence: Confidence.userSet,
    periodicity: Periodicity.year,
    applies: (p, s) => _yes,
    due: (p, s, f) => Due(Day(s.start.year, p.permitMonth, p.permitDay)),
    form: (s) => 'Business permit renewal',
    basis: (s) => 'RA 7160 as amended by RA 11032; city ordinance',
    dateRule:
        'The renewal date you set for the client\'s city (most use 20 '
        'January; some allow all of January or the permit anniversary). There '
        'is no yearly BIR registration fee any more.',
    sources: const <Source>[_permit],
    documents: const <String>[
      'Gross sales or receipts for last year',
      'Last year\'s permit and official receipts from the city',
      'Barangay clearance requirements (filed through the city form)',
    ],
  ),
];

Rule? ruleById(String id) {
  for (final r in allRules) {
    if (r.id == id) return r;
  }
  return null;
}

/// The slot of [rule] with this key (e.g. M2026-11, Y2026#2), or null.
Slot? slotByKey(Rule rule, String key) {
  final year = key.length < 5 ? null : int.tryParse(key.substring(1, 5));
  if (year == null) return null;
  for (final s in rule.slotsStartingIn(year)) {
    if (s.key == key) return s;
  }
  return null;
}

Day _tdsReturnDue(Slot s) => switch (s.start.month) {
  4 => Day(s.start.year, 7, 31),
  7 => Day(s.start.year, 10, 31),
  10 => Day(s.start.year + 1, 1, 31),
  _ => Day(s.start.year, 5, 31),
};
