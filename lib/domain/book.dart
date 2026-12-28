/// The firm's whole record: one append-only list of events.
///
/// Nothing is edited or deleted. A client profile change is a new version; a
/// wrong "filed" mark is cancelled by a [Voided] event that names it and says
/// why, and both stay visible. Every status the screens show is derived by
/// replaying this list, so the order in which corrections were recorded does
/// not change the result.
library;

import 'day.dart';
import 'profile.dart';
import 'rules.dart';

sealed class Event {
  const Event(this.seq, this.at);

  /// Position in the book, from 1, strictly increasing.
  final int seq;

  /// When the entry was recorded on this device (not the event date).
  final DateTime at;

  String get type;
  Map<String, Object?> body();

  Map<String, Object?> toJson() => <String, Object?>{
    'seq': seq,
    'at': at.toIso8601String(),
    'type': type,
    ...body(),
  };
}

/// A client profile version, effective from [from]. The first version of a
/// client also sets the day its calendar starts.
class ProfileSet extends Event {
  const ProfileSet(super.seq, super.at, this.clientId, this.from, this.profile);
  final String clientId;
  final Day from;
  final ClientProfile profile;
  @override
  String get type => 'profile';
  @override
  Map<String, Object?> body() => <String, Object?>{
    'client': clientId,
    'from': from.iso,
    'profile': profile.toJson(),
  };
}

class Filed extends Event {
  const Filed(super.seq, super.at, this.key, this.on, this.ref);
  final String key;

  /// The day the return was filed or the payment made, as the user states it.
  final Day on;

  /// Acknowledgement, ARN or reference number.
  final String ref;
  @override
  String get type => 'filed';
  @override
  Map<String, Object?> body() => <String, Object?>{
    'key': key,
    'on': on.iso,
    'ref': ref,
  };
}

class DocsReceived extends Event {
  const DocsReceived(super.seq, super.at, this.key, this.on);
  final String key;
  final Day on;
  @override
  String get type => 'docs';
  @override
  Map<String, Object?> body() => <String, Object?>{'key': key, 'on': on.iso};
}

class NotApplicable extends Event {
  const NotApplicable(super.seq, super.at, this.key, this.reason);
  final String key;
  final String reason;
  @override
  String get type => 'na';
  @override
  Map<String, Object?> body() => <String, Object?>{
    'key': key,
    'reason': reason,
  };
}

/// A notified extension of one period's due date, for every client
/// ([clientId] empty) or for one client.
class Extended extends Event {
  const Extended(
    super.seq,
    super.at,
    this.ruleId,
    this.slotKey,
    this.clientId,
    this.to,
    this.ref,
  );
  final String ruleId;
  final String slotKey;
  final String clientId;
  final Day to;

  /// Notification or circular number.
  final String ref;
  @override
  String get type => 'extended';
  @override
  Map<String, Object?> body() => <String, Object?>{
    'rule': ruleId,
    'slot': slotKey,
    'client': clientId,
    'to': to.iso,
    'ref': ref,
  };
}

/// A Philippine non-working day: BIR dates on it move to the next working day.
class Holiday extends Event {
  const Holiday(super.seq, super.at, this.day, this.name);
  final Day day;
  final String name;
  @override
  String get type => 'holiday';
  @override
  Map<String, Object?> body() => <String, Object?>{
    'day': day.iso,
    'name': name,
  };
}

class AgmHeld extends Event {
  const AgmHeld(super.seq, super.at, this.clientId, this.fyStart, this.on);
  final String clientId;
  final int fyStart;
  final Day on;
  @override
  String get type => 'agm';
  @override
  Map<String, Object?> body() => <String, Object?>{
    'client': clientId,
    'fy': fyStart,
    'on': on.iso,
  };
}

/// The user checked a rule's date against the current law.
class RuleConfirmed extends Event {
  const RuleConfirmed(super.seq, super.at, this.ruleId, this.on, this.note);
  final String ruleId;
  final Day on;
  final String note;
  @override
  String get type => 'confirmed';
  @override
  Map<String, Object?> body() => <String, Object?>{
    'rule': ruleId,
    'on': on.iso,
    'note': note,
  };
}

/// A document request message was written. Being prepared is not being sent.
class NudgePrepared extends Event {
  const NudgePrepared(
    super.seq,
    super.at,
    this.clientId,
    this.keys,
    this.text,
    this.on,
  );
  final String clientId;
  final List<String> keys;
  final String text;
  final Day on;
  @override
  String get type => 'nudge';
  @override
  Map<String, Object?> body() => <String, Object?>{
    'client': clientId,
    'keys': keys,
    'text': text,
    'on': on.iso,
  };
}

/// The user says they sent the prepared message from their own device.
class NudgeSent extends Event {
  const NudgeSent(super.seq, super.at, this.nudgeSeq, this.on);
  final int nudgeSeq;
  final Day on;
  @override
  String get type => 'sent';
  @override
  Map<String, Object?> body() => <String, Object?>{
    'nudge': nudgeSeq,
    'on': on.iso,
  };
}

/// Cancels an earlier entry. The earlier entry stays in the book, marked.
class Voided extends Event {
  const Voided(super.seq, super.at, this.target, this.reason);
  final int target;
  final String reason;
  @override
  String get type => 'void';
  @override
  Map<String, Object?> body() => <String, Object?>{
    'target': target,
    'reason': reason,
  };
}

/// Splits an occurrence key `client|rule|slot` into its three parts.
({String clientId, String ruleId, String slotKey})? splitKey(String key) {
  final p = key.split('|');
  if (p.length != 3 || p.any((e) => e.isEmpty)) return null;
  return (clientId: p[0], ruleId: p[1], slotKey: p[2]);
}

class Book {
  Book(List<Event> events) : events = List<Event>.unmodifiable(events) {
    _replay();
  }

  static final Book empty = Book(const <Event>[]);

  static const String format = 'two-regime-compliance-book';
  static const int version = 1;

  final List<Event> events;

  int get nextSeq => events.isEmpty ? 1 : events.last.seq + 1;

  // ---------------------------------------------------------- derived
  final Map<int, Event> _bySeq = <int, Event>{};
  final Map<int, Voided> _voids = <int, Voided>{};
  final Map<String, List<ProfileSet>> _versions = <String, List<ProfileSet>>{};
  final Map<String, Filed> _filed = <String, Filed>{};
  final Map<String, DocsReceived> _docs = <String, DocsReceived>{};
  final Map<String, NotApplicable> _na = <String, NotApplicable>{};
  final Map<String, Extended> _ext = <String, Extended>{};
  final Map<Day, Holiday> _holidays = <Day, Holiday>{};
  final Map<String, AgmHeld> _agm = <String, AgmHeld>{};
  final Map<String, RuleConfirmed> _confirmed = <String, RuleConfirmed>{};
  final Map<String, List<NudgePrepared>> _nudges =
      <String, List<NudgePrepared>>{};
  final Map<int, NudgeSent> _sent = <int, NudgeSent>{};

  void _replay() {
    for (final e in events) {
      _bySeq[e.seq] = e;
      if (e is Voided) _voids[e.target] = e;
    }
    // Where two live entries compete for one slot the earlier-recorded one
    // stands; [append] refuses to create a second, so this only matters for
    // a book merged by hand.
    void keep<K, T>(Map<K, T> map, K k, T e) {
      map.putIfAbsent(k, () => e);
    }

    for (final e in events) {
      if (_voids.containsKey(e.seq)) continue;
      switch (e) {
        case ProfileSet():
          (_versions[e.clientId] ??= <ProfileSet>[]).add(e);
        case Filed():
          keep(_filed, e.key, e);
        case DocsReceived():
          keep(_docs, e.key, e);
        case NotApplicable():
          keep(_na, e.key, e);
        case Extended():
          keep(_ext, _extKey(e.ruleId, e.slotKey, e.clientId), e);
        case Holiday():
          keep(_holidays, e.day, e);
        case AgmHeld():
          keep(_agm, '${e.clientId}|${e.fyStart}', e);
        case RuleConfirmed():
          _confirmed[e.ruleId] = e; // the latest check is the one to show
        case NudgePrepared():
          (_nudges[e.clientId] ??= <NudgePrepared>[]).add(e);
        case NudgeSent():
          keep(_sent, e.nudgeSeq, e);
        case Voided():
          break;
      }
    }
    for (final list in _versions.values) {
      // By effective day; for one day the later-recorded version wins.
      list.sort((a, b) {
        final c = a.from.compareTo(b.from);
        return c != 0 ? c : a.seq.compareTo(b.seq);
      });
    }
  }

  static String _extKey(String rule, String slot, String client) =>
      '$rule|$slot|$client';

  Event? bySeq(int seq) => _bySeq[seq];
  Voided? voidOf(int seq) => _voids[seq];
  bool isLive(int seq) => !_voids.containsKey(seq);

  List<String> get clientIds => _versions.keys.toList();

  /// Every version, superseded ones included, oldest first.
  List<ProfileSet> history(String clientId) =>
      _versions[clientId] ?? const <ProfileSet>[];

  /// The versions in force: one per effective day.
  List<ProfileSet> versions(String clientId) {
    final all = history(clientId);
    final out = <ProfileSet>[];
    for (final v in all) {
      if (out.isNotEmpty && out.last.from == v.from) {
        out[out.length - 1] = v;
      } else {
        out.add(v);
      }
    }
    return out;
  }

  /// The day this client's calendar starts.
  Day? trackFrom(String clientId) {
    final v = versions(clientId);
    return v.isEmpty ? null : v.first.from;
  }

  /// The profile in force on [day]; the first version for days before it.
  ClientProfile? profileOn(String clientId, Day day) {
    final v = versions(clientId);
    if (v.isEmpty) return null;
    var p = v.first.profile;
    for (final x in v) {
      if (x.from.isAfter(day)) break;
      p = x.profile;
    }
    return p;
  }

  /// Every version in force at some time from [start] to [end], earliest
  /// first.
  List<ClientProfile> profilesDuring(String clientId, Day start, Day end) {
    final first = profileOn(clientId, start);
    if (first == null) return const <ClientProfile>[];
    return <ClientProfile>[
      first,
      for (final v in versions(clientId))
        if (v.from.isAfter(start) && !v.from.isAfter(end)) v.profile,
    ];
  }

  ClientProfile? current(String clientId) {
    final v = versions(clientId);
    return v.isEmpty ? null : v.last.profile;
  }

  Filed? filed(String key) => _filed[key];
  DocsReceived? docs(String key) => _docs[key];
  NotApplicable? notApplicable(String key) => _na[key];
  AgmHeld? agm(String clientId, int fyStart) => _agm['$clientId|$fyStart'];
  RuleConfirmed? confirmation(String ruleId) => _confirmed[ruleId];
  NudgeSent? sentOf(int nudgeSeq) => _sent[nudgeSeq];

  List<NudgePrepared> nudges(String clientId) =>
      _nudges[clientId] ?? const <NudgePrepared>[];

  /// Every request ever written, void ones included, newest first.
  List<NudgePrepared> get allNudges =>
      events.whereType<NudgePrepared>().toList().reversed.toList();

  /// The client-specific extension if there is one, else the one for all.
  Extended? extension(String ruleId, String slotKey, String clientId) =>
      _ext[_extKey(ruleId, slotKey, clientId)] ??
      _ext[_extKey(ruleId, slotKey, '')];

  List<Extended> get extensions =>
      _ext.values.toList()..sort((a, b) => a.to.compareTo(b.to));

  bool isHoliday(Day d) => _holidays.containsKey(d);
  List<Holiday> get holidays =>
      _holidays.values.toList()..sort((a, b) => a.day.compareTo(b.day));

  /// Live entries that record something about one occurrence.
  List<Event> statusEventsFor(String key) => <Event>[
    ?_filed[key],
    ?_docs[key],
    ?_na[key],
  ];

  /// Every live status entry, keyed by occurrence.
  Set<String> get keysWithStatus => <String>{
    ..._filed.keys,
    ..._docs.keys,
    ..._na.keys,
  };

  // ---------------------------------------------------------- writing

  /// Adds one entry, or returns why it is refused. [today] is taken by the
  /// caller at the moment of entry.
  ({Book? book, String? error}) append(Event e, Day today) {
    final problem = _check(e, today);
    if (problem != null) return (book: null, error: problem);
    if (e.seq != nextSeq) {
      return (book: null, error: 'internal: entry number out of order');
    }
    return (book: Book(<Event>[...events, e]), error: null);
  }

  String? _check(Event e, Day today) {
    String? notFuture(Day d, String what) => d.isAfter(today)
        ? '$what cannot be after today (${today.label}).'
        : null;
    String? knownKey(String key) {
      final k = splitKey(key);
      if (k == null) return 'internal: bad occurrence key';
      if (!_versions.containsKey(k.clientId)) return 'Unknown client.';
      if (ruleById(k.ruleId) == null) return 'Unknown rule.';
      return null;
    }

    switch (e) {
      case ProfileSet():
        final problems = e.profile.problems();
        if (problems.isNotEmpty) return problems.first;
        if (e.from.isBefore(earliestTrackedDay)) {
          return 'This tool holds rules from ${earliestTrackedDay.label} '
              'only; start the calendar on or after that day.';
        }
        final first = trackFrom(e.clientId);
        if (first != null &&
            e.profile.country != current(e.clientId)!.country) {
          return 'A client cannot change country; add a new client instead.';
        }
        if (first == null && !e.profile.active) {
          return 'A new client must start active.';
        }
        return null;
      case Filed():
        final k = knownKey(e.key);
        if (k != null) return k;
        if (_na.containsKey(e.key)) {
          return 'This is marked not applicable; void that first.';
        }
        if (_filed.containsKey(e.key)) {
          return 'Already marked filed on ${_filed[e.key]!.on.label}. Void '
              'that entry first if it was wrong.';
        }
        // A wrong year typed for a filing would otherwise read "on time".
        // Only a permit is renewed before its year starts.
        final at = splitKey(e.key)!;
        final rule = ruleById(at.ruleId)!;
        final slot = slotByKey(rule, at.slotKey);
        if (slot == null) return 'internal: bad occurrence key';
        if (rule.regime != Regime.lgu && e.on.isBefore(slot.start)) {
          return 'The filing date (${e.on.label}) is before the period it '
              'covers starts (${slot.start.label}). Check the year.';
        }
        return notFuture(e.on, 'The filing date');
      case DocsReceived():
        final k = knownKey(e.key);
        if (k != null) return k;
        if (_docs.containsKey(e.key)) {
          return 'Documents already marked received.';
        }
        return notFuture(e.on, 'The day documents arrived');
      case NotApplicable():
        final k = knownKey(e.key);
        if (k != null) return k;
        if (e.reason.trim().isEmpty) return 'Say why it does not apply.';
        if (_filed.containsKey(e.key)) {
          return 'This is marked filed; void that first.';
        }
        if (_na.containsKey(e.key)) return 'Already marked not applicable.';
        return null;
      case Extended():
        if (ruleById(e.ruleId) == null) return 'Unknown rule.';
        if (e.clientId.isNotEmpty && !_versions.containsKey(e.clientId)) {
          return 'Unknown client.';
        }
        if (e.ref.trim().isEmpty) {
          return 'Enter the notification or circular number of the extension.';
        }
        if (_ext.containsKey(_extKey(e.ruleId, e.slotKey, e.clientId))) {
          return 'An extension is already recorded for this period; void it '
              'first.';
        }
        return null;
      case Holiday():
        if (_holidays.containsKey(e.day)) {
          return '${e.day.label} is already listed.';
        }
        if (e.name.trim().isEmpty) return 'Name the holiday.';
        return null;
      case AgmHeld():
        if (!_versions.containsKey(e.clientId)) return 'Unknown client.';
        if (_agm.containsKey('${e.clientId}|${e.fyStart}')) {
          return 'An AGM date is already recorded for this year; void it first.';
        }
        if (e.on.isBefore(Day(e.fyStart + 1, 4, 1))) {
          return 'The AGM for a year is held after that year ends.';
        }
        return notFuture(e.on, 'The AGM date');
      case RuleConfirmed():
        if (ruleById(e.ruleId) == null) return 'Unknown rule.';
        return notFuture(e.on, 'The check date');
      case NudgePrepared():
        if (!_versions.containsKey(e.clientId)) return 'Unknown client.';
        if (e.text.trim().isEmpty) return 'The message is empty.';
        if (e.keys.isEmpty) return 'Nothing to ask for.';
        return null;
      case NudgeSent():
        final n = _bySeq[e.nudgeSeq];
        if (n is! NudgePrepared || !isLive(n.seq)) {
          return 'That request does not exist.';
        }
        if (_sent.containsKey(e.nudgeSeq)) return 'Already marked sent.';
        if (e.on.isBefore(n.on)) {
          return 'It cannot be sent before it was written.';
        }
        return notFuture(e.on, 'The day it was sent');
      case Voided():
        final t = _bySeq[e.target];
        if (t == null) return 'There is no entry ${e.target}.';
        if (t is Voided || t is ProfileSet) {
          return 'That entry cannot be voided.';
        }
        if (_voids.containsKey(e.target)) return 'That entry is already void.';
        if (e.reason.trim().isEmpty) return 'Say why the entry was wrong.';
        // A message marked sent cannot be unwritten while its "sent" stands.
        if (t is NudgePrepared && _sent.containsKey(t.seq)) {
          return 'Void the "sent" mark first.';
        }
        return null;
    }
  }

  // ---------------------------------------------------------- JSON

  Map<String, Object?> toJson() => <String, Object?>{
    'format': format,
    'version': version,
    'events': <Object?>[for (final e in events) e.toJson()],
  };

  /// Reads a stored book. Throws [FormatException] for anything that is not a
  /// whole, well-formed book: a damaged file must never open as an empty one.
  static Book fromJson(Object? json) {
    if (json is! Map<String, Object?>) {
      throw const FormatException('not a book');
    }
    if (json['format'] != format) {
      throw const FormatException('not this tool\'s book');
    }
    if (json['version'] != version) {
      throw FormatException('book version ${json['version']} is not supported');
    }
    final list = json['events'];
    if (list is! List<Object?>) throw const FormatException('no events');
    final out = <Event>[];
    for (final raw in list) {
      if (raw is! Map<String, Object?>) {
        throw const FormatException('bad event');
      }
      final e = _event(raw);
      if (e.seq != (out.isEmpty ? 1 : out.last.seq + 1)) {
        throw FormatException('event ${e.seq} is out of sequence');
      }
      out.add(e);
    }
    return Book(out);
  }

  static Event _event(Map<String, Object?> j) {
    String s(String k) {
      final v = j[k];
      if (v is String) return v;
      throw FormatException('$k is not text');
    }

    int i(String k) {
      final v = j[k];
      if (v is int) return v;
      throw FormatException('$k is not a number');
    }

    final seq = i('seq');
    final at = DateTime.tryParse(s('at'));
    if (at == null) throw const FormatException('bad recording time');
    return switch (s('type')) {
      'profile' => ProfileSet(
        seq,
        at,
        s('client'),
        Day.parse(j['from']),
        ClientProfile.fromJson(_map(j['profile'])),
      ),
      'filed' => Filed(seq, at, s('key'), Day.parse(j['on']), s('ref')),
      'docs' => DocsReceived(seq, at, s('key'), Day.parse(j['on'])),
      'na' => NotApplicable(seq, at, s('key'), s('reason')),
      'extended' => Extended(
        seq,
        at,
        s('rule'),
        s('slot'),
        s('client'),
        Day.parse(j['to']),
        s('ref'),
      ),
      'holiday' => Holiday(seq, at, Day.parse(j['day']), s('name')),
      'agm' => AgmHeld(seq, at, s('client'), i('fy'), Day.parse(j['on'])),
      'confirmed' => RuleConfirmed(
        seq,
        at,
        s('rule'),
        Day.parse(j['on']),
        s('note'),
      ),
      'nudge' => NudgePrepared(
        seq,
        at,
        s('client'),
        _strings(j['keys']),
        s('text'),
        Day.parse(j['on']),
      ),
      'sent' => NudgeSent(seq, at, i('nudge'), Day.parse(j['on'])),
      'void' => Voided(seq, at, i('target'), s('reason')),
      final t => throw FormatException('unknown entry type $t'),
    };
  }

  static Map<String, Object?> _map(Object? v) {
    if (v is Map<String, Object?>) return v;
    throw const FormatException('profile is not an object');
  }

  static List<String> _strings(Object? v) {
    if (v is List<Object?> && v.every((e) => e is String)) {
      return v.cast<String>();
    }
    throw const FormatException('keys is not a list of text');
  }
}
