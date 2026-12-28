import 'package:flutter/material.dart';

import '../domain/book.dart';
import '../domain/calendar.dart';
import '../domain/day.dart';
import '../domain/profile.dart';
import '../domain/rules.dart';
import 'common.dart';

/// Adds a client, or records a new profile version for one.
class ProfileForm extends StatefulWidget {
  const ProfileForm({this.clientId, super.key});

  /// Null for a new client.
  final String? clientId;

  @override
  State<ProfileForm> createState() => _ProfileFormState();
}

class _ProfileFormState extends State<ProfileForm> {
  bool _ready = false;
  late ClientProfile _p;
  final _name = TextEditingController();
  final _contact = TextEditingController();
  final _phone = TextEditingController();
  final _email = TextEditingController();
  final _from = TextEditingController();
  final _sss = TextEditingController();
  final _phDigit = TextEditingController();
  final _city = TextEditingController();
  final _permitDay = TextEditingController();
  bool _correction = false;
  String? _error;

  bool get _isNew => widget.clientId == null;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_ready) return;
    _ready = true;
    final store = BookScope.read(context);
    final today = store.today;
    _p = _isNew
        ? const ClientProfile(name: '', country: Country.india)
        : store.book.current(widget.clientId!)!;
    _name.text = _p.name;
    _contact.text = _p.contactName;
    _phone.text = _p.phone;
    _email.text = _p.email;
    _sss.text = _p.sssDueDay?.toString() ?? '';
    _phDigit.text = _p.philhealthDigit?.toString() ?? '';
    _city.text = _p.city;
    _permitDay.text = '${_p.permitDay}';
    // Today, taken when the form opens; the user can change it.
    _from.text = _isNew ? Day(today.year, today.month, 1).iso : today.iso;
  }

  @override
  void dispose() {
    for (final c in <TextEditingController>[
      _name, _contact, _phone, _email, _from, _sss, _phDigit, _city, //
      _permitDay,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  void _set(ClientProfile Function(ClientProfile) f) => setState(() {
    _p = f(_p);
  });

  /// Reads a small whole number typed by the user: digits only.
  int? _smallInt(String text, String what, List<String> errors) {
    final t = text.trim();
    if (t.isEmpty) return null;
    if (!RegExp(r'^[0-9]{1,2}$').hasMatch(t)) {
      errors.add('$what must be a whole number ("$t" is not).');
      return null;
    }
    return int.parse(t);
  }

  Future<void> _save() async {
    final store = BookScope.read(context);
    final book = store.book;
    final errors = <String>[];
    final sss = _smallInt(_sss.text, 'The SSS due day', errors);
    final digit = _smallInt(_phDigit.text, 'The PhilHealth digit', errors);
    final permitDay =
        _smallInt(_permitDay.text, 'The permit renewal day', errors) ?? 0;
    final last = _isNew ? null : book.versions(widget.clientId!).last.from;
    final from = _correction ? last : Day.tryParse(_from.text);
    if (from == null) errors.add(dayError(_from.text)!);
    final p = _copy(
      _p,
      name: _name.text.trim(),
      contactName: _contact.text.trim(),
      phone: _phone.text.trim(),
      email: _email.text.trim(),
      sssDueDay: sss,
      philhealthDigit: digit,
      city: _city.text.trim(),
      permitDay: permitDay,
    );
    errors.addAll(p.problems());
    if (errors.isNotEmpty) {
      setState(() => _error = errors.join('\n'));
      return;
    }
    setState(() => _error = null);

    final others = <String>[
      for (final id in book.clientIds)
        if (id != widget.clientId) book.current(id)!.name,
    ];
    final alike = lookalikes(p.name, others);
    if (alike.isNotEmpty &&
        !await confirm(
          context,
          title: 'This looks like a client you already have',
          body:
              '"${p.name}" looks like: ${alike.join(', ')}. Two entries for '
              'one client split its dates and statuses. Save anyway only if '
              'it is a different business.',
          action: 'Save anyway',
        )) {
      return;
    }
    if (!mounted) return;

    final id = widget.clientId ?? store.newClientId();
    final today = store.today;
    if (!_isNew) {
      // Say what the change does to entries already recorded (trap 24).
      final tentative = book
          .append(ProfileSet(book.nextSeq, store.now, id, from!, p), today)
          .book;
      if (tentative != null) {
        final impact = profileChangeImpact(
          book,
          tentative,
          id,
          today,
          today.addDays(366),
        );
        if (impact.isNotEmpty &&
            !await confirm(
              context,
              title: 'This change affects recorded entries',
              body: impact.join('\n\n'),
              action: 'Save the change',
            )) {
          return;
        }
      }
    }
    if (!mounted) return;
    final ok = await record(
      context,
      (s, at) => ProfileSet(s, at, id, from!, p),
      done: _isNew ? 'Client added.' : 'Profile saved.',
    );
    if (ok && mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final india = _p.country == Country.india;
    final book = BookScope.of(context).book;
    final last = _isNew ? null : book.versions(widget.clientId!).last.from;
    final alike = lookalikes(_name.text, <String>[
      for (final id in book.clientIds)
        if (id != widget.clientId) book.current(id)!.name,
    ]);

    return Scaffold(
      appBar: AppBar(title: Text(_isNew ? 'Add client' : 'Change profile')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: <Widget>[
          if (_isNew)
            DropdownButtonFormField<Country>(
              initialValue: _p.country,
              decoration: const InputDecoration(labelText: 'Country'),
              items: <DropdownMenuItem<Country>>[
                for (final c in Country.values)
                  DropdownMenuItem<Country>(value: c, child: Text(c.label)),
              ],
              onChanged: (c) => _set((p) => _copy(p, country: c)),
            )
          else
            Text(_p.country.label, style: t.titleMedium),
          const SizedBox(height: 12),
          TextField(
            controller: _name,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(
              labelText: 'Client name (as registered)',
            ),
          ),
          if (alike.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                'Looks like an existing client: ${alike.join(', ')}',
                style: t.bodyMedium?.copyWith(
                  color: Theme.of(context).colorScheme.error,
                ),
              ),
            ),
          const SizedBox(height: 12),
          TextField(
            controller: _contact,
            decoration: const InputDecoration(labelText: 'Contact person'),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _phone,
            keyboardType: TextInputType.phone,
            decoration: const InputDecoration(
              labelText: 'WhatsApp number with country code',
              hintText: '+91 98123 45678 or +63 917 123 4567',
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _email,
            keyboardType: TextInputType.emailAddress,
            decoration: const InputDecoration(labelText: 'E-mail'),
          ),
          const SizedBox(height: 16),
          if (!_isNew)
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: _correction,
              onChanged: (v) => setState(() => _correction = v),
              title: const Text('This corrects a mistake'),
              subtitle: Text(
                _correction
                    ? 'Replaces the version in force from ${last!.label}. '
                          'Past dates are worked out again.'
                    : 'Off: the change applies from the day below; earlier '
                          'dates keep the old profile.',
              ),
            ),
          if (_isNew || !_correction)
            DayField(
              controller: _from,
              label: _isNew ? 'Calendar starts on' : 'Change takes effect on',
            ),
          if (_isNew)
            Text(
              'Dates due before this day are not listed. Earliest: '
              '${earliestTrackedDay.label}.',
              style: t.bodySmall,
            ),
          if (!_isNew)
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: _p.active,
              onChanged: (v) => _set((p) => _copy(p, active: v)),
              title: const Text('Engagement active'),
              subtitle: const Text(
                'Off: no new periods from the day above; dates already owed '
                'stay.',
              ),
            ),
          const SectionTitle('Filings'),
          if (india) ..._india(t) else ..._philippines(t),
          if (_error != null) ...<Widget>[
            const SizedBox(height: 12),
            Text(
              _error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ],
          const SizedBox(height: 20),
          FilledButton(onPressed: _save, child: const Text('Save')),
        ],
      ),
    );
  }

  List<Widget> _india(TextTheme t) => <Widget>[
    _drop<InEntity>(
      'Business form',
      InEntity.values,
      _p.inEntity,
      (v) => v.label,
      (v) => _set((p) => _copy(p, inEntity: v)),
    ),
    const SizedBox(height: 12),
    _drop<GstScheme>(
      'GST',
      GstScheme.values,
      _p.gst,
      (v) => v.label,
      (v) => _set((p) => _copy(p, gst: v)),
    ),
    if (_p.gst != GstScheme.none) ...<Widget>[
      const SizedBox(height: 12),
      DropdownButtonFormField<String>(
        initialValue: gstStates.contains(_p.gstState) ? _p.gstState : '',
        isExpanded: true,
        decoration: const InputDecoration(labelText: 'GST State'),
        items: <DropdownMenuItem<String>>[
          const DropdownMenuItem<String>(value: '', child: Text('Not chosen')),
          for (final s in gstStates)
            DropdownMenuItem<String>(value: s, child: Text(s)),
        ],
        onChanged: (v) => _set((p) => _copy(p, gstState: v ?? '')),
      ),
      if (_p.gst == GstScheme.qrmp && quarterly3bDay(_p.gstState) != null)
        Text(
          'Quarterly GSTR-3B on the ${quarterly3bDay(_p.gstState)}th.',
          style: t.bodySmall,
        ),
      const SizedBox(height: 12),
      _drop<TurnoverBand>(
        'Last year\'s aggregate turnover',
        TurnoverBand.values,
        _p.turnover,
        (v) => v.label,
        (v) => _set((p) => _copy(p, turnover: v)),
      ),
      Text(
        'Used for QRMP and for the GSTR-9 and 9C of the year just ended: '
        'update it each April, effective 1 April.',
        style: t.bodySmall,
      ),
    ],
    SwitchListTile(
      contentPadding: EdgeInsets.zero,
      value: _p.tdsNonSalary,
      onChanged: (v) => _set((p) => _copy(p, tdsNonSalary: v)),
      title: const Text('Deducts TDS on payments other than salary'),
    ),
    SwitchListTile(
      contentPadding: EdgeInsets.zero,
      value: _p.tdsSalary,
      onChanged: (v) => _set((p) => _copy(p, tdsSalary: v)),
      title: const Text('Deducts TDS on salary'),
    ),
    SwitchListTile(
      contentPadding: EdgeInsets.zero,
      value: _p.tcs,
      onChanged: (v) => _set((p) => _copy(p, tcs: v)),
      title: const Text('Collects TCS'),
    ),
    _drop<AdvanceTax>(
      'Advance tax',
      AdvanceTax.values,
      _p.advanceTax,
      (v) => v.label,
      (v) => _set((p) => _copy(p, advanceTax: v)),
    ),
    if (_p.inEntity == InEntity.company)
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        value: _p.msme1,
        onChanged: (v) => _set((p) => _copy(p, msme1: v)),
        title: const Text(
          'Owes micro or small suppliers over 45 days '
          '(MSME-1)',
        ),
      ),
  ];

  List<Widget> _philippines(TextTheme t) => <Widget>[
    _drop<PhTaxpayer>(
      'Taxpayer',
      PhTaxpayer.values,
      _p.phTaxpayer,
      (v) => v.label,
      (v) => _set((p) => _copy(p, phTaxpayer: v)),
    ),
    const SizedBox(height: 12),
    _drop<PhBusinessTax>(
      'Business tax',
      PhBusinessTax.values,
      _p.phBusinessTax,
      (v) => v.label,
      (v) => _set((p) => _copy(p, phBusinessTax: v)),
    ),
    SwitchListTile(
      contentPadding: EdgeInsets.zero,
      value: _p.phExpandedWithholding,
      onChanged: (v) => _set((p) => _copy(p, phExpandedWithholding: v)),
      title: const Text('Withholds expanded withholding tax on suppliers'),
    ),
    SwitchListTile(
      contentPadding: EdgeInsets.zero,
      value: _p.phEmployer,
      onChanged: (v) => _set((p) => _copy(p, phEmployer: v)),
      title: const Text('Has employees (1601-C, SSS, PhilHealth, Pag-IBIG)'),
    ),
    if (_p.phEmployer) ...<Widget>[
      TextField(
        controller: _sss,
        keyboardType: TextInputType.number,
        decoration: const InputDecoration(
          labelText: 'SSS: pay by this day of the next month',
          helperText:
              'Sources disagree on the SSS date: check current rules. '
              'Left empty, the calendar shows "date not set".',
          helperMaxLines: 3,
        ),
      ),
      const SizedBox(height: 12),
      TextField(
        controller: _phDigit,
        keyboardType: TextInputType.number,
        decoration: const InputDecoration(
          labelText: 'Last digit of the PhilHealth employer number',
        ),
      ),
      const SizedBox(height: 12),
      DropdownButtonFormField<PagibigGroup?>(
        initialValue: _p.pagibigGroup,
        isExpanded: true,
        decoration: const InputDecoration(
          labelText: 'Pag-IBIG window (first letter of employer name)',
        ),
        items: <DropdownMenuItem<PagibigGroup?>>[
          const DropdownMenuItem<PagibigGroup?>(child: Text('Not set')),
          for (final g in PagibigGroup.values)
            DropdownMenuItem<PagibigGroup?>(value: g, child: Text(g.label)),
        ],
        onChanged: (v) => _set((p) => _copy(p, pagibigGroup: () => v)),
      ),
    ],
    const SectionTitle('Mayor\'s permit'),
    TextField(
      controller: _city,
      decoration: const InputDecoration(labelText: 'City or municipality'),
    ),
    const SizedBox(height: 12),
    _drop<int>(
      'Renewal month',
      <int>[for (var m = 1; m <= 12; m++) m],
      _p.permitMonth,
      (m) => monthNames[m - 1],
      (v) => _set((p) => _copy(p, permitMonth: v)),
    ),
    const SizedBox(height: 12),
    TextField(
      controller: _permitDay,
      keyboardType: TextInputType.number,
      decoration: const InputDecoration(
        labelText: 'Renewal day',
        helperText: 'Most cities use 20 January; check the client\'s city.',
      ),
    ),
  ];

  Widget _drop<T>(
    String label,
    List<T> values,
    T current,
    String Function(T) text,
    void Function(T) onChanged,
  ) => DropdownButtonFormField<T>(
    initialValue: current,
    isExpanded: true,
    decoration: InputDecoration(labelText: label),
    items: <DropdownMenuItem<T>>[
      for (final v in values)
        DropdownMenuItem<T>(value: v, child: Text(text(v))),
    ],
    onChanged: (v) {
      if (v != null) onChanged(v);
    },
  );
}

ClientProfile _copy(
  ClientProfile p, {
  String? name,
  Country? country,
  bool? active,
  String? contactName,
  String? phone,
  String? email,
  GstScheme? gst,
  String? gstState,
  TurnoverBand? turnover,
  bool? tdsNonSalary,
  bool? tdsSalary,
  bool? tcs,
  AdvanceTax? advanceTax,
  InEntity? inEntity,
  bool? msme1,
  PhTaxpayer? phTaxpayer,
  PhBusinessTax? phBusinessTax,
  bool? phEmployer,
  bool? phExpandedWithholding,
  int? sssDueDay,
  int? philhealthDigit,
  PagibigGroup? Function()? pagibigGroup,
  String? city,
  int? permitMonth,
  int? permitDay,
}) => ClientProfile(
  name: name ?? p.name,
  country: country ?? p.country,
  active: active ?? p.active,
  contactName: contactName ?? p.contactName,
  phone: phone ?? p.phone,
  email: email ?? p.email,
  gst: gst ?? p.gst,
  gstState: gstState ?? p.gstState,
  turnover: turnover ?? p.turnover,
  tdsNonSalary: tdsNonSalary ?? p.tdsNonSalary,
  tdsSalary: tdsSalary ?? p.tdsSalary,
  tcs: tcs ?? p.tcs,
  advanceTax: advanceTax ?? p.advanceTax,
  inEntity: inEntity ?? p.inEntity,
  msme1: (inEntity ?? p.inEntity) == InEntity.company && (msme1 ?? p.msme1),
  phTaxpayer: phTaxpayer ?? p.phTaxpayer,
  phBusinessTax: phBusinessTax ?? p.phBusinessTax,
  phEmployer: phEmployer ?? p.phEmployer,
  phExpandedWithholding: phExpandedWithholding ?? p.phExpandedWithholding,
  // The text fields are read on save, so empty means "not set" there.
  sssDueDay: sssDueDay,
  philhealthDigit: philhealthDigit,
  pagibigGroup: pagibigGroup == null ? p.pagibigGroup : pagibigGroup(),
  city: city ?? p.city,
  permitMonth: permitMonth ?? p.permitMonth,
  permitDay: permitDay ?? p.permitDay,
);
