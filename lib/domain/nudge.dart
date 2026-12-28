/// Document-request messages to clients.
///
/// The tool only writes the message. The user sends it from their own phone
/// or mail app, then marks it sent; until then it shows as "written, not
/// marked sent". Nothing here, or anywhere in the app, sends anything.
library;

import 'calendar.dart';
import 'day.dart';
import 'profile.dart';

/// Dates worth asking documents for: not filed, not set aside, documents not
/// yet in, and due within [leadDays] of [today] or already overdue.
List<DueRow> nudgeCandidates(List<DueRow> rows, Day today, int leadDays) {
  final until = today.addDays(leadDays);
  return <DueRow>[
    for (final r in rows)
      if (!r.standing.closed &&
          r.docs != DocsStage.received &&
          r.o.due != null &&
          !r.o.due!.isAfter(until))
        r,
  ];
}

String composeNudge(ClientProfile client, List<DueRow> rows, Day today) {
  final hello = client.contactName.trim().isNotEmpty
      ? client.contactName.trim()
      : client.name.trim();
  final b = StringBuffer()
    ..writeln('Hello $hello,')
    ..writeln()
    ..writeln('For the filings below, please send us these documents:');
  for (final r in rows) {
    final due = r.o.due!;
    final when = due.isBefore(today)
        ? 'was due ${due.label}'
        : 'due ${due.label}';
    b
      ..writeln()
      ..writeln('${r.o.form}, ${r.o.periodLabel} ($when):');
    for (final d in r.o.rule.documents) {
      b.writeln('- $d');
    }
  }
  b
    ..writeln()
    ..writeln('Thank you.');
  return b.toString().trimRight();
}

/// A wa.me link with the message, or null when the client has no usable
/// number. The user taps it on their own device.
String? whatsappLink(ClientProfile client, String text) {
  final n = whatsappNumber(client.phone);
  return n == null
      ? null
      : 'https://wa.me/$n?text=${Uri.encodeComponent(text)}';
}

/// A mailto link, or null when the client has no plausible e-mail address.
String? mailtoLink(ClientProfile client, String subject, String text) {
  final e = client.email.trim();
  if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(e)) return null;
  return 'mailto:$e?subject=${Uri.encodeComponent(subject)}'
      '&body=${Uri.encodeComponent(text)}';
}
