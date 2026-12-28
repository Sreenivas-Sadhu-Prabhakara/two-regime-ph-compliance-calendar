import 'package:compliance_calendar/domain/book.dart';
import 'package:compliance_calendar/domain/calendar.dart';
import 'package:compliance_calendar/domain/day.dart';
import 'package:compliance_calendar/domain/profile.dart';

/// Builds a book one entry at a time, the way the app does.
class BookBuilder {
  BookBuilder(this.today);

  Day today;
  Book book = Book.empty;

  /// Appends, failing the test if the book refuses.
  Event add(Event Function(int seq, DateTime at) make) {
    final e = make(book.nextSeq, DateTime(2026, 12, 29, 10));
    final r = book.append(e, today);
    if (r.error != null) throw StateError(r.error!);
    book = r.book!;
    return e;
  }

  /// Appends and returns the refusal, or null if it was accepted.
  String? tryAdd(Event Function(int seq, DateTime at) make) {
    final r = book.append(make(book.nextSeq, DateTime(2026, 12, 29)), today);
    if (r.book != null) book = r.book!;
    return r.error;
  }

  void client(String id, Day from, ClientProfile p) =>
      add((s, at) => ProfileSet(s, at, id, from, p));

  List<DueRow> rows(String id, {Day? until}) =>
      rowsFor(book, id, today, until ?? today.addDays(60));

  DueRow row(String id, String ruleId, String slotKey, {Day? until}) =>
      rows(id, until: until).singleWhere(
        (r) => r.o.rule.id == ruleId && r.o.slot.key == slotKey,
        orElse: () => throw StateError('no $ruleId $slotKey for $id'),
      );
}

String key(String client, String rule, String slot) => '$client|$rule|$slot';

const ClientProfile inMonthly = ClientProfile(
  name: 'Asha Traders',
  country: Country.india,
  gst: GstScheme.monthly,
  gstState: 'Karnataka',
);

const ClientProfile phEmployer = ClientProfile(
  name: 'Bayani Foods Corp',
  country: Country.philippines,
  phTaxpayer: PhTaxpayer.corporation,
  phBusinessTax: PhBusinessTax.vat,
  phEmployer: true,
  phExpandedWithholding: true,
);
