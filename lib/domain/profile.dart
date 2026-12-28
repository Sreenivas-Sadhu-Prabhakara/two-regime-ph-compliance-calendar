/// What the calendar needs to know about one client.
///
/// A profile is never edited in place: a change is a new version with the day
/// it takes effect, so a client that moved from monthly GST to quarterly keeps
/// its old monthly dates for the months before the move.
library;

import 'day.dart';

enum Country {
  india('IN', 'India'),
  philippines('PH', 'Philippines');

  const Country(this.code, this.label);
  final String code;
  final String label;
}

// ---------------------------------------------------------------- India

enum GstScheme {
  none('Not registered for GST'),
  monthly('Regular, monthly returns'),
  qrmp('Regular, quarterly returns (QRMP)'),
  composition('Composition scheme');

  const GstScheme(this.label);
  final String label;
}

/// Last year's aggregate turnover, in the bands the GST annual return uses.
enum TurnoverBand {
  upTo2cr('Up to Rs 2 crore'),
  upTo5cr('Above Rs 2 crore, up to Rs 5 crore'),
  above5cr('Above Rs 5 crore');

  const TurnoverBand(this.label);
  final String label;
}

enum AdvanceTax {
  none('Not liable (or not tracked here)'),
  instalments('Four instalments'),
  presumptive('Presumptive scheme: one instalment by 15 March');

  const AdvanceTax(this.label);
  final String label;
}

enum InEntity {
  proprietor('Proprietor or individual'),
  firm('Partnership firm or other'),
  company('Company (private or public, not OPC)'),
  llp('LLP');

  const InEntity(this.label);
  final String label;
}

/// The quarterly GSTR-3B falls on the 22nd for these States and Union
/// Territories and on the 24th for the rest (CGST Rule 61(1)(ii),
/// Notification 82/2020-Central Tax). Choosing the State, not the day, keeps
/// a user from picking the wrong group.
const List<String> gstStates22 = <String>[
  'Andaman and Nicobar Islands', 'Andhra Pradesh', 'Chhattisgarh',
  'Dadra and Nagar Haveli and Daman and Diu', 'Goa', 'Gujarat', 'Karnataka',
  'Kerala', 'Lakshadweep', 'Madhya Pradesh', 'Maharashtra', 'Puducherry',
  'Tamil Nadu', 'Telangana', //
];
const List<String> gstStates24 = <String>[
  'Arunachal Pradesh', 'Assam', 'Bihar', 'Chandigarh', 'Delhi', 'Haryana',
  'Himachal Pradesh', 'Jammu and Kashmir', 'Jharkhand', 'Ladakh', 'Manipur',
  'Meghalaya', 'Mizoram', 'Nagaland', 'Odisha', 'Punjab', 'Rajasthan',
  'Sikkim', 'Tripura', 'Uttar Pradesh', 'Uttarakhand', 'West Bengal', //
];
final List<String> gstStates = <String>[...gstStates22, ...gstStates24]..sort();

/// 22 or 24, or null when the State is not set or not on either list.
int? quarterly3bDay(String state) {
  if (gstStates22.contains(state)) return 22;
  if (gstStates24.contains(state)) return 24;
  return null;
}

// ---------------------------------------------------------- Philippines

enum PhBusinessTax {
  none('No VAT or percentage tax return'),
  vat('VAT-registered (2550Q)'),
  percentage('Non-VAT, percentage tax (2551Q)'),
  eightPercent('Individual on the 8% option (no 2551Q)');

  const PhBusinessTax(this.label);
  final String label;
}

enum PhTaxpayer {
  individual('Individual (self-employed or professional)'),
  corporation('Corporation or partnership');

  const PhTaxpayer(this.label);
  final String label;
}

/// Pag-IBIG payment windows by the first character of the employer's
/// registered name. The window's last day is the date the calendar shows.
enum PagibigGroup {
  aToD('A to D: 10th to 14th', 14),
  eToL('E to L: 15th to 19th', 19),
  mToQ('M to Q: 20th to 24th', 24),
  rToZ('R to Z and numerals: 25th to month end', 31);

  const PagibigGroup(this.label, this.lastDay);
  final String label;

  /// 31 means the last day of the month.
  final int lastDay;
}

class ClientProfile {
  const ClientProfile({
    required this.name,
    required this.country,
    this.active = true,
    this.contactName = '',
    this.phone = '',
    this.email = '',
    this.gst = GstScheme.none,
    this.gstState = '',
    this.turnover = TurnoverBand.upTo2cr,
    this.tdsNonSalary = false,
    this.tdsSalary = false,
    this.tcs = false,
    this.advanceTax = AdvanceTax.none,
    this.inEntity = InEntity.proprietor,
    this.msme1 = false,
    this.phTaxpayer = PhTaxpayer.individual,
    this.phBusinessTax = PhBusinessTax.none,
    this.phEmployer = false,
    this.phExpandedWithholding = false,
    this.sssDueDay,
    this.philhealthDigit,
    this.pagibigGroup,
    this.city = '',
    this.permitMonth = 1,
    this.permitDay = 20,
  });

  final String name;
  final Country country;

  /// False once the engagement ends: no new dates after the version's day.
  final bool active;
  final String contactName;

  /// Digits with country code for a WhatsApp link, e.g. 919812345678.
  final String phone;
  final String email;

  // India
  final GstScheme gst;
  final String gstState;
  final TurnoverBand turnover;
  final bool tdsNonSalary;
  final bool tdsSalary;
  final bool tcs;
  final AdvanceTax advanceTax;
  final InEntity inEntity;

  /// Company with dues to micro or small suppliers older than 45 days.
  final bool msme1;

  // Philippines
  final PhTaxpayer phTaxpayer;
  final PhBusinessTax phBusinessTax;
  final bool phEmployer;
  final bool phExpandedWithholding;

  /// The day of the following month the client pays SSS by. Sources disagree,
  /// so the user sets it; null means "not set" and the calendar says so.
  final int? sssDueDay;

  /// Last digit of the PhilHealth employer number.
  final int? philhealthDigit;
  final PagibigGroup? pagibigGroup;

  /// The city or municipality that issues the Mayor's permit.
  final String city;
  final int permitMonth;
  final int permitDay;

  /// Problems that would make the calendar wrong, in words for the form.
  List<String> problems() {
    final out = <String>[];
    if (name.trim().isEmpty) out.add('Enter the client name.');
    if (country == Country.india) {
      if ((gst == GstScheme.qrmp) && quarterly3bDay(gstState) == null) {
        out.add(
          'Choose the GST State: the quarterly GSTR-3B date depends '
          'on it.',
        );
      }
      if (gst == GstScheme.qrmp && turnover == TurnoverBand.above5cr) {
        out.add(
          'QRMP is only open up to Rs 5 crore turnover; choose monthly '
          'returns or correct the turnover band.',
        );
      }
    } else {
      if (phBusinessTax == PhBusinessTax.eightPercent &&
          phTaxpayer != PhTaxpayer.individual) {
        out.add('The 8% option is for individuals only.');
      }
      final s = sssDueDay;
      if (s != null && (s < 1 || s > 31)) {
        out.add('The SSS due day must be 1 to 31.');
      }
      final p = philhealthDigit;
      if (p != null && (p < 0 || p > 9)) {
        out.add('The PhilHealth digit must be 0 to 9.');
      }
      if (permitMonth < 1 ||
          permitMonth > 12 ||
          permitDay < 1 ||
          permitDay > Day.endOfMonth(2025, permitMonth).day) {
        out.add('The permit renewal date is not a real day of the year.');
      }
    }
    if (phone.isNotEmpty && whatsappNumber(phone) == null) {
      out.add(
        'The phone must be the full number with country code, '
        'e.g. +91 98123 45678 or +63 917 123 4567.',
      );
    }
    return out;
  }

  /// This profile with another turnover band.
  ClientProfile withTurnover(TurnoverBand band) =>
      fromJson(<String, Object?>{...toJson(), 'turnover': band.name});

  Map<String, Object?> toJson() => <String, Object?>{
    'name': name,
    'country': country.name,
    'active': active,
    'contactName': contactName,
    'phone': phone,
    'email': email,
    'gst': gst.name,
    'gstState': gstState,
    'turnover': turnover.name,
    'tdsNonSalary': tdsNonSalary,
    'tdsSalary': tdsSalary,
    'tcs': tcs,
    'advanceTax': advanceTax.name,
    'inEntity': inEntity.name,
    'msme1': msme1,
    'phTaxpayer': phTaxpayer.name,
    'phBusinessTax': phBusinessTax.name,
    'phEmployer': phEmployer,
    'phExpandedWithholding': phExpandedWithholding,
    'sssDueDay': sssDueDay,
    'philhealthDigit': philhealthDigit,
    'pagibigGroup': pagibigGroup?.name,
    'city': city,
    'permitMonth': permitMonth,
    'permitDay': permitDay,
  };

  static ClientProfile fromJson(Map<String, Object?> j) {
    T pick<T extends Enum>(List<T> values, String key) {
      final v = j[key];
      for (final e in values) {
        if (e.name == v) return e;
      }
      throw FormatException('unknown $key: $v');
    }

    String str(String key) {
      final v = j[key];
      if (v is String) return v;
      throw FormatException('$key is not text');
    }

    bool flag(String key) {
      final v = j[key];
      if (v is bool) return v;
      throw FormatException('$key is not true/false');
    }

    int? optInt(String key) {
      final v = j[key];
      if (v == null || v is int) return v as int?;
      throw FormatException('$key is not a whole number');
    }

    final pg = j['pagibigGroup'];
    return ClientProfile(
      name: str('name'),
      country: pick(Country.values, 'country'),
      active: flag('active'),
      contactName: str('contactName'),
      phone: str('phone'),
      email: str('email'),
      gst: pick(GstScheme.values, 'gst'),
      gstState: str('gstState'),
      turnover: pick(TurnoverBand.values, 'turnover'),
      tdsNonSalary: flag('tdsNonSalary'),
      tdsSalary: flag('tdsSalary'),
      tcs: flag('tcs'),
      advanceTax: pick(AdvanceTax.values, 'advanceTax'),
      inEntity: pick(InEntity.values, 'inEntity'),
      msme1: flag('msme1'),
      phTaxpayer: pick(PhTaxpayer.values, 'phTaxpayer'),
      phBusinessTax: pick(PhBusinessTax.values, 'phBusinessTax'),
      phEmployer: flag('phEmployer'),
      phExpandedWithholding: flag('phExpandedWithholding'),
      sssDueDay: optInt('sssDueDay'),
      philhealthDigit: optInt('philhealthDigit'),
      pagibigGroup: pg == null
          ? null
          : pick(PagibigGroup.values, 'pagibigGroup'),
      city: str('city'),
      permitMonth: optInt('permitMonth') ?? 1,
      permitDay: optInt('permitDay') ?? 20,
    );
  }
}

/// The digits wa.me wants (country code first, no plus), or null when the
/// text is not a plausible full international number. Spaces, dashes, dots
/// and brackets are allowed as separators; letters are not.
String? whatsappNumber(String typed) {
  final t = typed.trim();
  if (!RegExp(r'^\+?[0-9 ()\-.]+$').hasMatch(t)) return null;
  final digits = t.replaceAll(RegExp(r'[^0-9]'), '');
  // A local number without its country code would message a stranger
  // abroad, so only numbers starting 91 (India) or 63 (Philippines) with
  // the right length pass.
  if (RegExp(r'^91[6-9][0-9]{9}$').hasMatch(digits)) return digits;
  if (RegExp(r'^639[0-9]{9}$').hasMatch(digits)) return digits;
  return null;
}

/// "A.B.C. Traders" and "abc traders" are one client typed two ways.
String nameKey(String name) {
  var k = name.toLowerCase();
  k = k
      .replaceAll(RegExp(r'private\s+limited'), 'pvtltd')
      .replaceAll(RegExp(r'\bpvt\.?\s*ltd\.?'), 'pvtltd')
      .replaceAll(RegExp(r'\bcorporation\b'), 'corp')
      .replaceAll(RegExp(r'\bincorporated\b'), 'inc')
      .replaceAll(RegExp(r'\blimited\b'), 'ltd');
  return k.replaceAll(RegExp(r'[^a-z0-9]'), '');
}

/// Existing names that look like [name]: equal once case, spacing and
/// punctuation are gone, or one contained in the other.
List<String> lookalikes(String name, Iterable<String> existing) {
  final k = nameKey(name);
  if (k.isEmpty) return const <String>[];
  return <String>[
    for (final e in existing)
      if (_alike(k, nameKey(e))) e,
  ];
}

bool _alike(String a, String b) {
  if (b.isEmpty) return false;
  if (a == b) return true;
  final shorter = a.length < b.length ? a : b;
  final longer = a.length < b.length ? b : a;
  return shorter.length >= 4 && longer.contains(shorter);
}
