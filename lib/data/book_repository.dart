import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../domain/book.dart';

/// What opening the stored book found.
class Opened {
  const Opened(this.book, {this.damaged, this.raw});

  final Book book;

  /// Set when the stored text could not be read as a book. The app then
  /// refuses to write, so the damaged text is not overwritten by accident.
  final String? damaged;

  /// The stored text, kept so the user can copy it out before starting over.
  final String? raw;
}

/// Keeps the whole book as one JSON document in this device's app storage.
///
/// There is no server and no sync: nothing in this class opens a socket.
class BookRepository {
  BookRepository(SharedPreferences prefs) : _prefs = prefs;

  /// For a device that gave the app no storage: it works, keeps nothing, and
  /// says so.
  BookRepository.unavailable() : _prefs = null;

  static const String storageKey = 'two-regime-calendar.book.v1';

  final SharedPreferences? _prefs;

  bool get isPersistent => _prefs != null;

  Opened open() {
    final raw = _prefs?.getString(storageKey);
    if (raw == null) return Opened(Book.empty);
    try {
      return Opened(Book.fromJson(jsonDecode(raw)));
    } on FormatException catch (e) {
      return Opened(Book.empty, damaged: e.message, raw: raw);
    }
  }

  /// False if the platform refused to store it.
  Future<bool> save(Book book) async {
    final prefs = _prefs;
    if (prefs == null) return false;
    try {
      return await prefs.setString(storageKey, jsonEncode(book.toJson()));
    } on Exception {
      return false;
    }
  }

  /// Removes the stored book. Only after the user confirms.
  Future<bool> clear() async => await _prefs?.remove(storageKey) ?? true;
}
