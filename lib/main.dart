import 'dart:async';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'data/book_repository.dart';
import 'data/book_store.dart';
import 'ui/board_screen.dart';
import 'ui/clients_screen.dart';
import 'ui/common.dart';
import 'ui/nudge_screen.dart';
import 'ui/rules_screen.dart';
import 'ui/theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  BookRepository repository;
  try {
    repository = BookRepository(await SharedPreferences.getInstance());
  } on Exception {
    repository = BookRepository.unavailable();
  }
  runApp(CalendarApp(store: BookStore(repository)));
}

class CalendarApp extends StatelessWidget {
  const CalendarApp({required this.store, super.key});
  final BookStore store;

  @override
  Widget build(BuildContext context) => BookScope(
    notifier: store,
    child: MaterialApp(
      title: 'Two-Regime Compliance Calendar',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      home: const HomeShell(),
    ),
  );
}

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});
  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> with WidgetsBindingObserver {
  int _tab = 0;
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // A board left open past midnight must not keep showing yesterday.
    _tick = Timer.periodic(
      const Duration(minutes: 1),
      (_) => BookScope.read(context).checkDay(),
    );
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => BookScope.read(context).checkDay(),
    );
  }

  @override
  void dispose() {
    _tick?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  // Coming back to the app on a new day must not show yesterday's board.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) BookScope.read(context).checkDay();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: IndexedStack(
      index: _tab,
      children: const <Widget>[
        BoardScreen(),
        ClientsScreen(),
        RequestsScreen(),
        RulesScreen(),
      ],
    ),
    bottomNavigationBar: NavigationBar(
      selectedIndex: _tab,
      onDestinationSelected: (i) => setState(() => _tab = i),
      destinations: const <NavigationDestination>[
        NavigationDestination(icon: Icon(Icons.dashboard), label: 'Board'),
        NavigationDestination(icon: Icon(Icons.people), label: 'Clients'),
        NavigationDestination(icon: Icon(Icons.mail), label: 'Requests'),
        NavigationDestination(icon: Icon(Icons.rule), label: 'Rules'),
      ],
    ),
  );
}
