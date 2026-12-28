/// The board as a CSV file for a spreadsheet.
library;

import 'calendar.dart';
import 'day.dart';

const List<String> csvHeader = <String>[
  'Client', 'Country', 'Regime', 'Form', 'Period', 'Due', 'Statutory date',
  'Date note', 'Status', 'Filed on', 'Reference', 'Documents', 'Basis',
  'Rule check', //
];

String boardCsv(
  List<DueRow> rows,
  Day today,
  String Function(String) clientName,
) {
  final lines = <String>[
    _line(<String>[
      'Compliance calendar as of ${today.iso}. Dates marked '
          '"check current rules" are not confirmed.',
    ]),
    _line(csvHeader),
  ];
  for (final r in rows) {
    final o = r.o;
    final note = <String>[
      if (o.movedFrom != null)
        'moved from ${o.movedFrom!.iso} (weekend/holiday)',
      if (o.extension != null)
        'extended to ${o.extension!.to.iso} by ${o.extension!.ref}',
    ].join('; ');
    lines.add(
      _line(<String>[
        clientName(o.clientId),
        o.rule.country.code,
        o.rule.regime.label,
        o.form,
        o.periodLabel,
        o.due?.iso ?? '',
        o.statutory?.iso ?? '',
        note,
        r.statusText,
        r.filed?.on.iso ?? '',
        r.filed?.ref ?? '',
        r.docsText,
        o.basis,
        r.unconfirmed ? 'check current rules' : 'ok',
      ]),
    );
  }
  return '${lines.join('\r\n')}\r\n';
}

String _line(List<String> cells) => cells.map(_cell).join(',');

String _cell(String v) {
  // A cell starting with = + - @ would run as a formula in a spreadsheet.
  var t = v;
  if (t.isNotEmpty && '=+-@'.contains(t[0])) t = "'$t";
  if (t.contains(RegExp(r'[",\r\n]'))) t = '"${t.replaceAll('"', '""')}"';
  return t;
}
