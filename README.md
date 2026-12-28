# Two-Regime (IN + PH) Compliance Calendar for Accountants

A per-client statutory calendar and status board for accountants whose clients file in India
(GST, TDS/TCS, advance tax, ROC/MCA) and in the Philippines (BIR, SSS, PhilHealth, Pag-IBIG,
the Mayor's business permit), with document-request messages to clients that you send yourself.
Part of [Open MSME](https://sreenivas-sadhu-prabhakara.github.io/openmsme/), open-source tools
for micro and small businesses in India and the Philippines.

Explainer and a worked example: `docs/index.html` (the Pages site).

## What it does

- **Clients and profiles.** Each client has a country and a profile (GST scheme and State,
  turnover band, TDS/TCS, advance tax, company or LLP; or BIR taxpayer type, VAT or percentage
  tax, employer, expanded withholding, SSS due day, PhilHealth digit, Pag-IBIG window, city
  permit date). A profile change is a new version effective from a day, so earlier periods keep
  the old rules; a period in which the change falls is owed under either version, so a change in
  mid-month or mid-quarter never leaves that period with nothing due; a correction replaces the version for its own day, and the app lists the
  recorded entries the change would affect before it saves.
- **Calendar.** From the profile and one rules file (`lib/domain/rules.dart`) the app lists every
  date from the client's start day forward. An old overdue date never drops out. A date that
  needs a value the user has not given (SSS due day, AGM date, PhilHealth digit, Pag-IBIG window)
  appears as **"Date not set"** at the top of the board, never silently left out. Filings the
  profile leaves out are listed under "Not in this calendar" with the reason.
- **Status board.** Overdue, date not set, due today, due within 7 days, then later dates, across
  all clients, as of today (read from the clock each time, and redrawn on resume and at midnight).
  CSV export through the share sheet; the file name carries only the date.
- **Status log.** Filed (date and acknowledgement), documents received, not applicable (with a
  reason), notified extensions (for every client or one), AGM dates, Philippine holidays and
  rule confirmations are entries in one append-only book. Nothing is edited or deleted; a wrong
  entry is voided with a reason and stays visible. Statuses are derived by replaying the book, so
  a correction recorded late gives the same board as one recorded in order (tested). The book is
  **not** hash-chained and the tool does not claim to be tamper-evident.
- **Document requests.** For one client, the app picks open dates due within 10/20/45 days (or
  overdue) without documents, and writes an editable message listing each filing and the papers
  it needs. It gives a `wa.me` link, a `mailto:` link, Share and Copy. It sends nothing. A request
  shows as "written, not marked sent" until the user taps "I sent it today".

## Who it's for

CA firms and BPO bookkeeping teams serving Indian and Philippine SME clients.

## The rules it implements

Checked on 22 December 2026 unless stated. "Two checks" means confirmed by two independent
reviews of the law for the Open MSME catalog on that date. Everything else shows **"Check current
rules"** in the app until the user confirms it on the Rules tab.

| Obligation | Date the app uses | Basis printed | Confidence | Source (read) |
|---|---|---|---|---|
| GSTR-1 monthly | 11th of next month; no Sunday shift | CGST Rule 59 | two checks | [TaxGST](https://taxgst.in/november-gstr-3b-due-20-december-2026/) (22 Dec 2026) |
| GSTR-1 quarterly (QRMP) | 13th of month after quarter | CGST Rule 59 | secondary | [ClearTax](https://cleartax.in/s/gstr-1) (29 Dec 2026) |
| GSTR-3B monthly | 20th of next month | CGST Rule 61 | two checks | [TaxGST](https://taxgst.in/november-gstr-3b-due-20-december-2026/) |
| GSTR-3B quarterly | 22nd or 24th after quarter, by State | Rule 61(1)(ii), Notification 82/2020-CT | two checks | [TaxGST](https://taxgst.in/november-gstr-3b-due-20-december-2026/); [TaxGuru, 13 Oct 2026](https://taxguru.in/?p=1089582) |
| PMT-06 (QRMP) | 25th of next month, months 1–2 of quarter | Rules 61(3), 61A | two checks | [TaxGuru](https://taxguru.in/goods-and-service-tax/november-2026-gst-pmt-06-due-25-december-qrmp-35-percent-challan-assessment-interest-controls.html) |
| CMP-08 / GSTR-4 | 18th after quarter / 30 June after year | CGST Rule 62 | two checks | [CBIC Rule 62](https://taxinformation.cbic.gov.in/content/html/tax_repository/gst/rules/cgst_rules/active/chapter8/rule62_v1.00.html) |
| GSTR-9 / 9C | 31 December after year; 9 above Rs 2 crore (optional below), 9C above Rs 5 crore, judged on the turnover band in force when the return falls due (the profile's "last year's turnover", updated each April) | CGST s.44 | secondary | [AAP Tax Law](https://www.aaptaxlaw.com/gst-online/gstr-9-gstr-9c-annual-return-due-date-fy-2025-26-late-fee.html) |
| Rule 37A supplier check / reversal and s.16(4) credit cut-off | 30 September / 30 November after year | CGST Rule 37A; s.16(4) | two checks | [CBIC Rule 37A](https://taxinformation.cbic.gov.in/content/html/tax_repository/gst/rules/cgst_rules/active/chapter5/rule37a_v1.00.html) |
| TDS/TCS deposit | 7th of next month; March TDS on 30 April. A client that collects TCS is shown 7 April for March (TCS collected in March is due 7 April under Rule 37CA of the 1962 Rules; sources differ on whether the 2026 Rules moved it to 30 April, so the earlier date is shown) | Rule 218, Income-tax Rules 2026 (Rules 30 and 37CA of the 1962 Rules before April 2026) | two checks for TDS; TCS in March: check current rules | [TaxGuru](https://taxguru.in/income-tax/7-october-2026-tds-tcs-deposit-deadline-income-tax-act-2025-compliance-guide.html); [TaxHeal](https://www.taxheal.com/?p=117418) (29 Dec 2026) |
| TDS returns | 31 Jul, 31 Oct, 31 Jan, 31 May; Form 140 / 138 from April 2026, 26Q / 24Q before | Rule 218 | two checks | [Taxmann](https://www.taxmann.com/post/blog/section-393-income-tax-act-2025-tds); [BCAS](https://bcasonline.org/wp-content/uploads/2026/04/Convergence-Divergence-Provisions-Procedures-of-TDS-and-TCS-Changes-in-Income-Tax-Act-2025-vs-Income-Tax-Act-1961.pdf) |
| TCS return | From April 2026 the TDS dates, Form 143; before, 15th after quarter (15 May for Q4), Form 27EQ | Rule 218 / Rule 31AA | secondary (pre-April 2026 dates not checked) | [BCAS](https://bcasonline.org/wp-content/uploads/2026/04/Convergence-Divergence-Provisions-Procedures-of-TDS-and-TCS-Changes-in-Income-Tax-Act-2025-vs-Income-Tax-Act-1961.pdf) |
| TDS certificates, non-salary | 15 Aug, 15 Nov, 15 Feb, 15 Jun; Form 131 (16A before) | Income-tax Rules 2026 | two checks | [Taxmann](https://www.taxmann.com/post/blog/section-393-income-tax-act-2025-tds) |
| Advance tax | 15 Jun, 15 Sep, 15 Dec, 15 Mar; presumptive: 15 Mar only | s.408 of the 2025 Act (s.211 of 1961 for FY 2025-26) | two checks | [Taxmann](https://www.taxmann.com/post/blog/advance-tax-income-tax-act-2025) |
| AGM, AOC-4, MGT-7/7A | 30 September; AGM + 30 days; AGM + 60 days | Companies Act 2013 ss.96, 137, 92(4) | secondary (ROC not checked on 22 Dec 2026) | [Open MSME ROC/MCA tracker](https://sreenivas-sadhu-prabhakara.github.io/roc-mca-llp-filing-deadline-penalty/) |
| DPT-3, MSME-1 | 30 June; 31 Oct and 30 Apr | Deposits Rules 2014 r.16; Specified Companies Order 2019 | secondary | same |
| LLP Form 11 / Form 8 | 30 May / 30 October | LLP Act ss.35, 34 | secondary | same |
| BIR 1601-C | 10th of next month; December on 15 January | NIRC s.81; RR 2-98 | secondary (one source) | [Aureada Law 2026 calendar](https://www.aureadalaw.com/post/2026-sec-bir-bsp-compliance-calendar-philippines-deadlines-requirements-and-penalties) |
| BIR 0619-E / 1601-EQ | 10th of next month for months 1–2 / last day of month after quarter | RR 2-98 as amended; NIRC s.58 | secondary | same |
| BIR 1604-C / 1604-E | 31 January / 1 March | RR 2-98 as amended by RR 11-2018 | secondary | same |
| BIR 2550Q / 2551Q | 25 days after quarter end (2550M not filed) | NIRC ss.114, 128 | secondary | same |
| BIR 1701Q / 1701 | 15 May, 15 Aug, 15 Nov / 15 April | NIRC ss.74, 51 | secondary | same |
| BIR 1702Q / 1702 | 60 days after each of Q1–Q3 / 15 April (calendar year) | NIRC ss.75, 77 | secondary | same |
| BIR date on weekend or listed holiday | Next working day | law_check of 22 Dec 2026 | — | same |
| SSS | Day of next month **set by the user** (sources disagree) | RA 11199; SSS Circular 2024-006 | user-set | [SSS Circular 2024-006](https://www.sss.gov.ph/wp-content/uploads/2024/12/Cir-2024-006-Employers-scaled.jpg) |
| PhilHealth | Next month, employer number ending 0–4: by 15th; 5–9: by 20th | RA 11223 | secondary | [SweldoPH 2026 guide](https://sweldoph.com/guides/payroll-remittance-deadlines-2026) |
| Pag-IBIG | Next month, by first letter of employer name: A–D 14th, E–L 19th, M–Q 24th, R–Z month end | HDMF Circular 460 | secondary | same |
| Mayor's permit | Date **set per client's city**, default 20 January | RA 7160 as amended by RA 11032 | user-set | [Aureada Law permit guide](https://www.aureadalaw.com/post/2026-business-permit-renewal-guide-philippines) |

No yearly BIR registration fee or Form 0605 task is listed (abolished under RA 11976).

## Install and run

Flutter 3.44 or newer.

```sh
flutter pub get
flutter run        # on a connected phone or emulator
flutter test       # dates, status log, nudges, storage, every screen at 390x844 and text scale 1.3
flutter analyze
```

Layout: `lib/domain/` is pure Dart (rules, calendar, append-only book, nudges, CSV; a test fails
if Flutter or a network import creeps in), `lib/data/` is storage, `lib/ui/` the screens.
Dependencies: `shared_preferences` (the book on the device) and `share_plus` (hand a message or
CSV to the user's own apps).

## Who can read the data

One JSON document in the app's own storage (`shared_preferences`) on that device. Anyone who can
open the app on the device, or read its app storage (a device backup, a rooted phone), can read
client names, phone numbers and e-mails. Nothing is sent anywhere; there is no server and no
sync, and two devices do not share a book. Exported CSV files go wherever the user shares them.
A damaged stored book is refused (not opened as empty), and nothing new is saved until the user
copies it out and chooses to start over.

## Scope and accuracy: what it does NOT do

- It is a planning aid. It files nothing, pays nothing and does not make anyone compliant.
- Rules marked "check current rules" (all BIR dates, PhilHealth and Pag-IBIG windows, ROC/MCA
  dates, quarterly GSTR-1, GSTR-9/9C, pre-April-2026 TCS dates, and the user-set SSS and permit
  dates) rest on one source or on the user's own value.
- Not covered: Indian income-tax returns, GSTR-5 and other non-resident returns, IFF, event-based ROC
  forms, director KYC, ADT-1, SEC reports, local taxes beyond the Mayor's permit, fiscal years
  other than April–March (India) or calendar years (Philippines), one-off amnesties and waivers,
  dates before 1 April 2025, and the GST changes in the Bills introduced on 21 December 2026.
- No Philippine holiday list is built in; until the user adds the proclaimed non-working days,
  BIR dates move off weekends only.
- No late fees, interest or penalties. For those see the sibling tools
  [ROC/MCA penalty tracker](https://sreenivas-sadhu-prabhakara.github.io/roc-mca-llp-filing-deadline-penalty/)
  and [BIR deadline calendar](https://sreenivas-sadhu-prabhakara.github.io/bir-deadline-calendar-by-taxpayer-type/).
- "Today" is the device's date. A Philippine client's deadline seen from India is judged by the
  Indian date, which can differ by a day near midnight.
- The document lists in requests are this tool's suggestions, not law.

MIT licensed.
