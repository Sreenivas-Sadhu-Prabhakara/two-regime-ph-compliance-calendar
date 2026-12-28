import 'dart:convert';

import 'package:compliance_calendar/data/book_repository.dart';
import 'package:compliance_calendar/data/book_store.dart';
import 'package:compliance_calendar/domain/book.dart';
import 'package:compliance_calendar/domain/day.dart';
import 'package:compliance_calendar/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support.dart';

/// The real widget tree over a book in memory, on a phone-sized screen.
/// An overflow anywhere throws, so opening a screen is itself a check.
Future<BookStore> pumpApp(
  WidgetTester tester, {
  double textScale = 1.0,
  Book? book,
  DateTime? now,
}) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1.0;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  final store = BookStore(
    BookRepository.unavailable(),
    clock: () => now ?? DateTime(2026, 12, 29, 10),
  );
  if (book != null) {
    for (final e in book.events) {
      expect(await store.add((s, at) => e), isNull);
    }
  }
  await tester.pumpWidget(CalendarApp(store: store));
  await tester.pumpAndSettle();
  return store;
}

/// One Indian and one Philippine client, with a filing and a request.
Book sampleBook() {
  final b = BookBuilder(Day(2026, 12, 29))
    ..client('a', Day(2026, 12, 1), inMonthly)
    ..client('ph', Day(2026, 12, 1), phEmployer);
  b.add(
    (s, at) => Filed(
      s,
      at,
      key('a', 'in-gstr1-m', 'M2026-11'),
      Day(2026, 12, 12),
      'ARN-1',
    ),
  );
  b.add(
    (s, at) => NudgePrepared(
      s,
      at,
      'ph',
      <String>[key('ph', 'ph-1601c', 'M2026-12')],
      'Please send the payroll',
      Day(2026, 12, 28),
    ),
  );
  return b.book;
}

/// Drags the visible screen's list until [f] is built, or fails.
Future<void> scrollTo(WidgetTester tester, Finder f, {double dy = -300}) async {
  for (var i = 0; i < 200 && f.evaluate().isEmpty; i++) {
    // From the left margin, so the drag never lands in a text field.
    await tester.dragFrom(const Offset(6, 500), Offset(0, dy));
    await tester.pump();
  }
  await tester.pumpAndSettle();
  expect(f, findsWidgets);
}

Future<void> seeText(WidgetTester tester, String text) =>
    scrollTo(tester, find.text(text));

Future<void> tapText(WidgetTester tester, String text) async {
  if (find.text(text).evaluate().isEmpty) {
    // Lazy lists build only what is on screen: scroll to it first.
    await seeText(tester, text);
  }
  final f = find.text(text).last;
  await tester.ensureVisible(f);
  await tester.pumpAndSettle();
  await tester.tap(f);
  await tester.pumpAndSettle();
}

Future<void> openEveryScreen(WidgetTester tester) async {
  expect(find.text('Status board'), findsOneWidget);
  expect(find.textContaining('As of Tue 29 Dec 2026'), findsOneWidget);

  // A board card opens its sheet.
  await tapText(tester, 'GSTR-3B · Nov 2026');
  expect(find.text('Mark filed'), findsOneWidget);
  await tester.tapAt(const Offset(195, 20));
  await tester.pumpAndSettle();

  await tapText(tester, 'Clients');
  expect(find.text('Asha Traders'), findsOneWidget);
  await tapText(tester, 'Bayani Foods Corp');
  // Scroll the whole calendar so every card is built (and laid out).
  await seeText(tester, 'Not in this calendar');
  await seeText(tester, 'Profile history');
  await scrollTo(tester, find.text('Request documents'), dy: 300);
  await tester.dragFrom(const Offset(6, 300), const Offset(0, 2000));
  await tester.pumpAndSettle();
  await tapText(tester, 'Request documents');
  await seeText(tester, 'Save as written');
  await tester.pageBack();
  await tester.pumpAndSettle();
  await tapText(tester, 'Change profile');
  expect(find.text('This corrects a mistake'), findsOneWidget);
  await tester.pageBack();
  await tester.pumpAndSettle();
  await tester.pageBack();
  await tester.pumpAndSettle();
  await tapText(tester, 'Add client');
  expect(find.text('Calendar starts on'), findsOneWidget);
  await tester.pageBack();
  await tester.pumpAndSettle();

  await tapText(tester, 'Requests');
  expect(find.textContaining('NOT marked sent'), findsOneWidget);
  await tapText(tester, 'Bayani Foods Corp');
  await seeText(tester, 'I sent it today');
  await tester.pageBack();
  await tester.pumpAndSettle();

  await tapText(tester, 'Rules');
  expect(find.text('Rules and sources'), findsOneWidget);
  await seeText(tester, 'Your data');
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('every screen opens on a phone', (tester) async {
    await pumpApp(tester, book: sampleBook());
    await openEveryScreen(tester);
  });

  testWidgets('every screen opens at text scale 1.3', (tester) async {
    await pumpApp(tester, book: sampleBook(), textScale: 1.3);
    await openEveryScreen(tester);
  });

  testWidgets('an empty book says so instead of "all clear"', (tester) async {
    await pumpApp(tester);
    expect(find.textContaining('No clients yet'), findsOneWidget);
    expect(find.textContaining('Nothing overdue'), findsNothing);
    expect(find.textContaining('gave the app no storage'), findsOneWidget);
  });

  testWidgets('adding a client from the form puts its dates on the board', (
    tester,
  ) async {
    final store = await pumpApp(tester);
    await tapText(tester, 'Clients');
    await tapText(tester, 'Add client');
    await tester.enterText(
      find.widgetWithText(TextField, 'Client name (as registered)'),
      'Asha Traders',
    );
    // GST: choose monthly returns and a State.
    await tapText(tester, 'Not registered for GST');
    await tapText(tester, 'Regular, monthly returns');
    await tapText(tester, 'Not chosen');
    await tapText(tester, 'Karnataka');
    expect(store.book.events, isEmpty, reason: 'nothing saved before Save');
    await tapText(tester, 'Save');
    expect(store.book.clientIds, hasLength(1));
    final id = store.book.clientIds.single;
    expect(store.book.trackFrom(id), Day(2026, 12, 1));
    await tapText(tester, 'Board');
    // GSTR-3B for November was due Sun 20 Dec 2026: overdue on 29 Dec.
    expect(find.text('Overdue by 9 days'), findsWidgets);
    expect(find.text('Due Sun 20 Dec 2026'), findsOneWidget);
  });

  testWidgets('a look-alike name asks before adding a second client', (
    tester,
  ) async {
    final store = await pumpApp(tester, book: sampleBook());
    await tapText(tester, 'Clients');
    await tapText(tester, 'Add client');
    await tester.enterText(
      find.widgetWithText(TextField, 'Client name (as registered)'),
      'asha  traders.',
    );
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Looks like an existing client'),
      findsOneWidget,
    );
    await tapText(tester, 'Save');
    expect(find.text('This looks like a client you already have'), findsOne);
    await tapText(tester, 'Cancel');
    expect(store.book.clientIds, hasLength(2));
  });

  testWidgets('marking filed from the sheet records it once', (tester) async {
    final store = await pumpApp(tester, book: sampleBook());
    await tapText(tester, 'GSTR-3B · Nov 2026');
    await tapText(tester, 'Mark filed');
    await tester.enterText(
      find.widgetWithText(TextField, 'Filed or paid on'),
      '2026-12-2O',
    );
    await tapText(tester, 'Save');
    expect(find.textContaining('is not a date'), findsOneWidget);
    await tester.enterText(
      find.widgetWithText(TextField, 'Filed or paid on'),
      '2026-12-22',
    );
    await tapText(tester, 'Save');
    final f = store.book.filed(key('a', 'in-gstr3b-m', 'M2026-11'));
    expect(f?.on, Day(2026, 12, 22));
    expect(find.textContaining('2 days after the due date'), findsWidgets);
  });

  testWidgets('a refused filing says why, above the sheet', (tester) async {
    // Review fix: the refusal was a SnackBar behind the modal sheet, so a
    // refused entry closed its dialog with no visible reason.
    final store = await pumpApp(tester, book: sampleBook());
    await tapText(tester, 'GSTR-3B · Nov 2026');
    await tapText(tester, 'Mark filed');
    await tester.enterText(
      find.widgetWithText(TextField, 'Filed or paid on'),
      '2025-12-22',
    );
    await tapText(tester, 'Save');
    expect(store.book.filed(key('a', 'in-gstr3b-m', 'M2026-11')), isNull);
    final why = find.textContaining('before the period it covers starts');
    expect(why, findsOneWidget);
    expect(
      find.ancestor(of: why, matching: find.byType(AlertDialog)),
      findsOneWidget,
    );
    await tapText(tester, 'OK');
    expect(find.text('Mark filed'), findsOneWidget);
  });

  testWidgets('a written request stays "not marked sent" until marked', (
    tester,
  ) async {
    final store = await pumpApp(tester, book: sampleBook());
    await tapText(tester, 'Requests');
    await tapText(tester, 'Bayani Foods Corp');
    expect(find.textContaining('Not marked sent'), findsOneWidget);
    await tapText(tester, 'I sent it today');
    final n = store.book.allNudges.single;
    expect(store.book.sentOf(n.seq)?.on, Day(2026, 12, 29));
    expect(find.textContaining('Marked sent by you'), findsOneWidget);
  });

  testWidgets('the board date follows the clock, not the day it opened', (
    tester,
  ) async {
    var now = DateTime(2026, 12, 19, 23, 59);
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final store = BookStore(BookRepository.unavailable(), clock: () => now);
    for (final e in sampleBook().events) {
      await store.add((s, at) => e);
    }
    await tester.pumpWidget(CalendarApp(store: store));
    await tester.pumpAndSettle();
    expect(find.textContaining('As of Sat 19 Dec 2026'), findsOneWidget);
    now = DateTime(2026, 12, 21, 8);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(find.textContaining('As of Mon 21 Dec 2026'), findsOneWidget);
    await seeText(tester, 'Overdue by 1 day');

    // Left open in the foreground past midnight: the minute check redraws.
    now = DateTime(2026, 12, 22, 0, 1);
    await tester.pump(const Duration(minutes: 1));
    await tester.pumpAndSettle();
    await scrollTo(
      tester,
      find.textContaining('As of Tue 22 Dec 2026'),
      dy: 300,
    );
  });

  group('storage', () {
    test('a damaged stored book is refused and never overwritten', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        BookRepository.storageKey: '{"format":"two-regime-compliance-bo',
      });
      final prefs = await SharedPreferences.getInstance();
      final store = BookStore(BookRepository(prefs));
      expect(store.damaged, isNotNull);
      expect(store.damagedRaw, '{"format":"two-regime-compliance-bo');
      final err = await store.add(
        (s, at) => ProfileSet(s, at, 'a', Day(2026, 12, 1), inMonthly),
      );
      expect(err, contains('damaged'));
      expect(
        prefs.getString(BookRepository.storageKey),
        '{"format":"two-regime-compliance-bo',
      );
    });

    test('a saved book reopens with every entry', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final prefs = await SharedPreferences.getInstance();
      final store = BookStore(
        BookRepository(prefs),
        clock: () => DateTime(2026, 12, 29),
      );
      for (final e in sampleBook().events) {
        expect(await store.add((s, at) => e), isNull);
      }
      final again = BookStore(BookRepository(prefs));
      expect(again.damaged, isNull);
      expect(jsonEncode(again.book.toJson()), jsonEncode(store.book.toJson()));
    });
  });
}
