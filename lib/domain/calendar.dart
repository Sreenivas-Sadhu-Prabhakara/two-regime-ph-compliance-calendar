/// Turns a client's profile and the rules into dated occurrences, and the
/// book's entries into a status for each.
library;

import 'book.dart';
import 'day.dart';
import 'profile.dart';
import 'rules.dart';

/// A date is "due soon" this many days ahead.
const int dueSoonDays = 7;

class Occurrence {
  Occurrence({
    required this.clientId,
    required this.rule,
    required this.slot,
    required this.profile,
    required this.statutory,
    required this.due,
    required this.missing,
    required this.movedFrom,
    required this.extension,
    required this.placeAt,
  });

  final String clientId;
  final Rule rule;
  final Slot slot;

  /// The profile version this date was worked out from.
  final ClientProfile profile;

  /// The date the rule gives, before any move or extension.
  final Day? statutory;

  /// The date that counts: moved to a working day and/or extended.
  final Day? due;

  /// Why there is no date, e.g. "enter the AGM date".
  final String? missing;

  /// Set when a BIR date was moved off a weekend or holiday.
  final Day? movedFrom;
  final Extended? extension;

  /// Where a row with no date sits until it has one.
  final Day placeAt;

  String get key => '$clientId|${rule.id}|${slot.key}';
  String get form => rule.form(slot);
  String get basis => rule.basis(slot);
  String get periodLabel => slot.label(rule.country);

  /// The day used to place an occurrence with no date.
  Day get sortDay => due ?? placeAt;
}

class ClientCalendar {
  const ClientCalendar(this.occurrences, this.excluded);
  final List<Occurrence> occurrences;

  /// Rule id to the reason it does not apply (from the current profile).
  final Map<String, String> excluded;
}

class _Facts implements DueFacts {
  _Facts(this.book, this.clientId);
  final Book book;
  final String clientId;
  @override
  Day? agmFor(int fyStart) => book.agm(clientId, fyStart)?.on;
}

/// BIR dates that land on a Saturday, Sunday or listed holiday move to the
/// next working day.
Day nextWorkingDay(Day d, bool Function(Day) isHoliday) {
  var x = d;
  while (x.isWeekend || isHoliday(x)) {
    x = x.addDays(1);
  }
  return x;
}

/// Every occurrence for [clientId] whose date (or, with no date, period end)
/// falls from the client's start day to [until]. Nothing before the start day
/// is listed; nothing after it is ever dropped, however old.
ClientCalendar calendarFor(Book book, String clientId, Day until) {
  final from = book.trackFrom(clientId);
  final now = book.current(clientId);
  if (from == null || now == null) {
    return const ClientCalendar(<Occurrence>[], <String, String>{});
  }
  final facts = _Facts(book, clientId);
  final out = <Occurrence>[];
  final excluded = <String, String>{};

  for (final rule in allRules) {
    if (rule.country != now.country) continue;
    // A yearly slot can fall due over a year after its period starts.
    for (var y = from.year - 2; y <= until.year; y++) {
      for (final slot in rule.slotsStartingIn(y)) {
        // Owed if any version in force during the period calls for it: a
        // change in mid-period (a first employee, a GST registration, a move
        // to QRMP) must not leave that period with nothing due.
        ClientProfile? p;
        for (var v in book.profilesDuring(
          clientId,
          maxDay(slot.start, from),
          slot.end,
        )) {
          if (rule.turnoverOfThePeriod) {
            // "Last year's turnover" as it stands when the return falls due.
            final at = rule.due(v, slot, facts).day ?? slot.end;
            v = v.withTurnover(book.profileOn(clientId, at)!.turnover);
          }
          if (v.active && rule.applies(v, slot) is Yes) {
            p = v;
            break;
          }
        }
        if (p == null) continue;
        final d = rule.due(p, slot, facts);
        final statutory = d.day;
        Day? due = statutory;
        Day? movedFrom;
        if (statutory != null && rule.rollsToWorkingDay) {
          due = nextWorkingDay(statutory, book.isHoliday);
          if (due != statutory) movedFrom = statutory;
        }
        final ext = book.extension(rule.id, slot.key, clientId);
        if (ext != null) due = ext.to;
        final place = due ?? d.placeAt;
        if (place.isBefore(from) || place.isAfter(until)) continue;
        out.add(
          Occurrence(
            clientId: clientId,
            rule: rule,
            slot: slot,
            profile: p,
            statutory: statutory,
            due: due,
            missing: d.missing,
            movedFrom: movedFrom,
            extension: ext,
            placeAt: place,
          ),
        );
      }
    }
    // Explain the rules the client's current profile leaves out.
    final probe = rule.slotsStartingIn(until.year).first;
    final a = rule.applies(now, probe);
    if (a is Excluded) {
      excluded[rule.id] = a.reason;
    }
  }
  out.sort((a, b) {
    final c = a.sortDay.compareTo(b.sortDay);
    return c != 0 ? c : a.form.compareTo(b.form);
  });
  return ClientCalendar(out, excluded);
}

// ------------------------------------------------------------ status

enum Standing {
  dateNotSet('Date not set'),
  overdue('Overdue'),
  dueToday('Due today'),
  dueSoon('Due soon'),
  upcoming('Upcoming'),
  filedLate('Filed late'),
  filedOnTime('Filed on time'),
  filedNoDate('Filed, no due date to compare'),
  notApplicable('Not applicable');

  const Standing(this.label);
  final String label;

  bool get needsAction =>
      this == dateNotSet ||
      this == overdue ||
      this == dueToday ||
      this == dueSoon;
  bool get closed =>
      this == filedLate ||
      this == filedOnTime ||
      this == filedNoDate ||
      this == notApplicable;
}

enum DocsStage { none, prepared, sent, received }

class DueRow {
  DueRow(
    this.o,
    this.standing,
    this.days,
    this.filed,
    this.na,
    this.docs,
    this.docsOn,
    this.unconfirmed,
  );

  final Occurrence o;
  final Standing standing;

  /// Days overdue, days late, or days left, by [standing].
  final int days;
  final Filed? filed;
  final NotApplicable? na;
  final DocsStage docs;
  final Day? docsOn;

  /// The rule's date has not been confirmed by the user.
  final bool unconfirmed;

  String get statusText => switch (standing) {
    Standing.dateNotSet => 'Date not set: ${o.missing}',
    Standing.overdue => 'Overdue by ${_days(days)}',
    Standing.dueToday => 'Due today',
    Standing.dueSoon => 'Due in ${_days(days)}',
    Standing.upcoming => 'Due in ${_days(days)}',
    Standing.filedLate =>
      'Filed ${filed!.on.label}, ${_days(days)} after the due date',
    Standing.filedOnTime => 'Filed ${filed!.on.label}',
    Standing.filedNoDate =>
      'Filed ${filed!.on.label}; on time or late is unknown: ${o.missing}',
    Standing.notApplicable => 'Not applicable: ${na!.reason}',
  };

  String get docsText => switch (docs) {
    DocsStage.none => 'Documents not requested',
    DocsStage.prepared => 'Request written ${docsOn!.label}, not marked sent',
    DocsStage.sent => 'Request sent ${docsOn!.label}, documents not received',
    DocsStage.received => 'Documents received ${docsOn!.label}',
  };
}

String _days(int n) => n == 1 ? '1 day' : '$n days';

DueRow rowFor(Book book, Occurrence o, Day today) {
  final filed = book.filed(o.key);
  final na = book.notApplicable(o.key);
  final due = o.due;
  Standing st;
  var days = 0;
  if (na != null) {
    st = Standing.notApplicable;
  } else if (filed != null) {
    // With no date to compare against, a filing cannot be called on time.
    if (due != null && filed.on.isAfter(due)) {
      st = Standing.filedLate;
      days = due.daysUntil(filed.on);
    } else {
      st = due == null ? Standing.filedNoDate : Standing.filedOnTime;
    }
  } else if (due == null) {
    st = Standing.dateNotSet;
  } else if (due.isBefore(today)) {
    st = Standing.overdue;
    days = due.daysUntil(today);
  } else if (due == today) {
    st = Standing.dueToday;
  } else {
    days = today.daysUntil(due);
    st = days <= dueSoonDays ? Standing.dueSoon : Standing.upcoming;
  }

  var docs = DocsStage.none;
  Day? docsOn;
  final received = book.docs(o.key);
  if (received != null) {
    docs = DocsStage.received;
    docsOn = received.on;
  } else {
    // The latest live request for this occurrence.
    for (final n in book.nudges(o.clientId).reversed) {
      if (!n.keys.contains(o.key)) continue;
      final sent = book.sentOf(n.seq);
      docs = sent != null ? DocsStage.sent : DocsStage.prepared;
      docsOn = sent?.on ?? n.on;
      break;
    }
  }
  final unconfirmed =
      o.rule.confidence != Confidence.checked &&
      book.confirmation(o.rule.id) == null;
  return DueRow(o, st, days, filed, na, docs, docsOn, unconfirmed);
}

List<DueRow> rowsFor(Book book, String clientId, Day today, Day until) =>
    <DueRow>[
      for (final o in calendarFor(book, clientId, until).occurrences)
        rowFor(book, o, today),
    ];

/// Everything for every client, from each client's start day to
/// [today] + [horizonDays].
class Board {
  Board(this.book, this.today, this.horizonDays) {
    final until = today.addDays(horizonDays);
    for (final id in book.clientIds) {
      all.addAll(rowsFor(book, id, today, until));
    }
    all.sort((a, b) {
      final c = a.standing.index.compareTo(b.standing.index);
      if (c != 0) return c;
      return a.o.sortDay.compareTo(b.o.sortDay);
    });
  }

  final Book book;
  final Day today;
  final int horizonDays;
  final List<DueRow> all = <DueRow>[];

  List<DueRow> get attention =>
      all.where((r) => r.standing.needsAction).toList();

  int count(Standing s) => all.where((r) => r.standing == s).length;

  /// Status entries that no longer match any date in a calendar, e.g. after
  /// a profile change removed the obligation they were recorded against.
  /// A status entered ahead for a date past the horizon is not one of them.
  List<String> get orphanKeys {
    final far = today.addDays(horizonDays + 800);
    final known = <String>{
      for (final id in book.clientIds)
        for (final o in calendarFor(book, id, far).occurrences) o.key,
    };
    return <String>[
      for (final k in book.keysWithStatus)
        if (!known.contains(k)) k,
    ];
  }
}

/// What a profile change would do to entries already recorded, said before it
/// is saved: recorded statuses that would no longer match a date, and
/// filings whose due date moves.
List<String> profileChangeImpact(
  Book before,
  Book after,
  String clientId,
  Day today,
  Day until,
) {
  final was = {
    for (final r in rowsFor(before, clientId, today, until)) r.o.key: r,
  };
  final now = {
    for (final r in rowsFor(after, clientId, today, until)) r.o.key: r,
  };
  final out = <String>[];
  for (final r in was.values) {
    final recorded =
        r.filed != null || r.na != null || r.docs == DocsStage.received;
    if (!recorded) continue;
    final n = now[r.o.key];
    final what = '${r.o.form}, ${r.o.periodLabel}';
    if (n == null) {
      out.add(
        '$what: recorded as "${r.standing.closed ? r.statusText : r.docsText}"'
        ' would no longer be in the calendar.',
      );
    } else if (r.filed != null && n.o.due != r.o.due) {
      out.add(
        '$what: due date changes from ${r.o.due?.label ?? 'not set'} '
        'to ${n.o.due?.label ?? 'not set'}; now "${n.statusText}".',
      );
    }
  }
  return out;
}
