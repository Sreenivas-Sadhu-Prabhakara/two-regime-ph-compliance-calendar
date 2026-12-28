// Misleading way 5: a request shown as sent when it was only written.
import 'package:compliance_calendar/domain/book.dart';
import 'package:compliance_calendar/domain/calendar.dart';
import 'package:compliance_calendar/domain/day.dart';
import 'package:compliance_calendar/domain/nudge.dart';
import 'package:compliance_calendar/domain/profile.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart';

void main() {
  const client = ClientProfile(
    name: 'Asha Traders',
    country: Country.india,
    contactName: 'Asha',
    phone: '+91 98123 45678',
    email: 'asha@example.com',
    gst: GstScheme.monthly,
    gstState: 'Karnataka',
  );

  BookBuilder book() =>
      BookBuilder(Day(2026, 12, 5))..client('a', Day(2026, 12, 1), client);

  test('candidates: open, documents not in, due within the lead time', () {
    final b = book();
    final picked = nudgeCandidates(
      b.rows('a'),
      b.today,
      10,
    ).map((r) => r.o.form).toList();
    // GSTR-1 due 11 Dec and GSTR-3B due 20 Dec; only the first is in 10 days.
    expect(picked, <String>['GSTR-1']);
    b.add(
      (s, at) => DocsReceived(
        s,
        at,
        key('a', 'in-gstr1-m', 'M2026-11'),
        Day(2026, 12, 5),
      ),
    );
    expect(nudgeCandidates(b.rows('a'), b.today, 10), isEmpty);
  });

  test('the message names each form, period, date and document', () {
    final b = BookBuilder(Day(2026, 12, 22))
      ..client('a', Day(2026, 12, 1), client);
    final rows = nudgeCandidates(b.rows('a'), b.today, 10);
    final text = composeNudge(client, rows, b.today);
    expect(text, startsWith('Hello Asha,'));
    expect(text, contains('GSTR-3B, Nov 2026 (was due 20 Dec 2026):'));
    expect(text, contains('- Purchase invoices for the month'));
  });

  test('written is not sent; sent only when the user marks it', () {
    final b = book();
    final k = key('a', 'in-gstr1-m', 'M2026-11');
    final n = b.add(
      (s, at) => NudgePrepared(s, at, 'a', <String>[k], 'Please send', b.today),
    );
    var r = b.row('a', 'in-gstr1-m', 'M2026-11');
    expect(r.docs, DocsStage.prepared);
    expect(r.docsText, contains('not marked sent'));

    expect(
      b.tryAdd((s, at) => NudgeSent(s, at, n.seq, Day(2026, 12, 4))),
      contains('before it was written'),
    );
    b.add((s, at) => NudgeSent(s, at, n.seq, b.today));
    r = b.row('a', 'in-gstr1-m', 'M2026-11');
    expect(r.docs, DocsStage.sent);
    expect(r.docsText, contains('documents not received'));
    expect(
      b.tryAdd((s, at) => NudgeSent(s, at, n.seq, b.today)),
      contains('Already marked sent'),
    );
    expect(
      b.tryAdd((s, at) => Voided(s, at, n.seq, 'oops')),
      contains('"sent" mark first'),
    );
  });

  test('wa.me and mailto links carry the text; bad numbers get none', () {
    expect(
      whatsappLink(client, 'Hi & bye'),
      'https://wa.me/919812345678?text=Hi%20%26%20bye',
    );
    expect(
      mailtoLink(client, 'Docs', 'a b'),
      'mailto:asha@example.com?subject=Docs&body=a%20b',
    );
    // A local number without the country code would reach a stranger.
    expect(whatsappNumber('98123 45678'), isNull);
    expect(whatsappNumber('0917 123 4567'), isNull);
    expect(whatsappNumber('+63 917 123 4567'), '639171234567');
    expect(whatsappNumber('+91 98123 4567x'), isNull);
    const noPhone = ClientProfile(name: 'N', country: Country.india);
    expect(whatsappLink(noPhone, 'x'), isNull);
    expect(mailtoLink(noPhone, 'x', 'y'), isNull);
  });

  test('a profile with a bad phone number is refused', () {
    const bad = ClientProfile(
      name: 'N',
      country: Country.india,
      phone: '98123 45678',
    );
    expect(bad.problems().single, contains('country code'));
  });
}
