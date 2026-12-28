import 'package:flutter/foundation.dart';

import '../domain/book.dart';
import '../domain/day.dart';
import 'book_repository.dart';

/// Holds the book the app shows and writes every entry to storage before
/// showing it.
class BookStore extends ChangeNotifier {
  BookStore(this._repository, {DateTime Function()? clock})
    : _clock = clock ?? DateTime.now {
    final opened = _repository.open();
    _book = opened.book;
    damaged = opened.damaged;
    damagedRaw = opened.raw;
  }

  final BookRepository _repository;
  final DateTime Function() _clock;

  late Book _book;
  Book get book => _book;

  /// Why the stored book could not be read; null when it was fine.
  String? damaged;
  String? damagedRaw;

  bool get isPersistent => _repository.isPersistent;

  /// Today, read from the clock every time it is asked for, so a screen left
  /// open overnight does not keep yesterday.
  Day get today => Day.fromDateTime(_clock());
  DateTime get now => _clock();

  Day? _shownDay;

  /// Tells the screens to redraw if the day has changed since they last
  /// drew, e.g. on coming back to the app or at midnight.
  void checkDay() {
    final d = today;
    if (_shownDay != null && d != _shownDay) notifyListeners();
    _shownDay = d;
  }

  /// Board look-ahead in days.
  int horizonDays = 60;

  void setHorizon(int days) {
    horizonDays = days;
    notifyListeners();
  }

  /// Adds one entry. Returns null on success or the reason it was refused.
  /// The book in memory changes only after storage has taken the entry.
  Future<String?> add(Event Function(int seq, DateTime at) make) async {
    if (damaged != null) {
      return 'The stored book is damaged, so nothing new is saved. Copy the '
          'stored text out first (Rules tab), then start a new book.';
    }
    final r = _book.append(make(_book.nextSeq, _clock()), today);
    if (r.error != null) return r.error;
    final next = r.book!;
    if (_repository.isPersistent && !await _repository.save(next)) {
      return 'This device would not store the entry. Nothing was changed.';
    }
    _book = next;
    notifyListeners();
    return null;
  }

  /// Throws away the damaged book and starts empty. The caller confirms first.
  Future<void> startOver() async {
    await _repository.clear();
    _book = Book.empty;
    damaged = null;
    damagedRaw = null;
    notifyListeners();
  }

  int _ids = 0;

  /// A new client id: unique on this device.
  String newClientId() {
    _ids++;
    return 'c${_clock().microsecondsSinceEpoch.toRadixString(36)}$_ids';
  }
}
