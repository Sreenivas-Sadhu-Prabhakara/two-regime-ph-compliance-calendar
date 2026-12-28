import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../data/book_store.dart';
import '../domain/book.dart';
import '../domain/day.dart';

/// Hands the book down the tree and rebuilds screens when it changes.
class BookScope extends InheritedNotifier<BookStore> {
  const BookScope({
    required BookStore super.notifier,
    required super.child,
    super.key,
  });

  static BookStore of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<BookScope>()!.notifier!;

  static BookStore read(BuildContext context) =>
      context.getInheritedWidgetOfExactType<BookScope>()!.notifier!;
}

void showMessage(BuildContext context, String text) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));
}

/// Adds an entry and reports a refusal; true when it was saved.
Future<bool> record(
  BuildContext context,
  Event Function(int seq, DateTime at) make, {
  String? done,
}) async {
  final error = await BookScope.read(context).add(make);
  if (!context.mounted) return error == null;
  if (error != null) {
    // A dialog, not a SnackBar: a SnackBar sits behind an open bottom sheet,
    // where a refusal would go unseen.
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Not saved'),
        content: Text(error),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('OK'),
          ),
        ],
      ),
    );
    return false;
  }
  if (done != null) showMessage(context, done);
  return true;
}

Future<bool> confirm(
  BuildContext context, {
  required String title,
  required String body,
  required String action,
}) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: SingleChildScrollView(child: Text(body)),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, true),
          child: Text(action),
        ),
      ],
    ),
  );
  return ok ?? false;
}

/// Asks for one line of text; null if cancelled.
Future<String?> askText(
  BuildContext context, {
  required String title,
  required String label,
  String action = 'Save',
}) async {
  final c = TextEditingController();
  final out = await showDialog<String>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: TextField(
        controller: c,
        autofocus: true,
        decoration: InputDecoration(labelText: label),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, c.text),
          child: Text(action),
        ),
      ],
    ),
  );
  c.dispose();
  return out;
}

/// Hands text or a file to the system share sheet; the user chooses where it
/// goes. Where sharing is not available it goes to the clipboard instead.
Future<void> shareText(
  BuildContext context,
  String text, {
  String? fileName,
}) async {
  try {
    await SharePlus.instance.share(
      fileName == null
          ? ShareParams(text: text)
          : ShareParams(
              files: <XFile>[
                XFile.fromData(
                  Uint8List.fromList(utf8.encode(text)),
                  mimeType: 'text/csv',
                  name: fileName,
                ),
              ],
              fileNameOverrides: <String>[fileName],
            ),
    );
  } on Exception {
    if (!context.mounted) return;
    await copyText(context, text, what: fileName ?? 'The text');
  }
}

Future<void> copyText(
  BuildContext context,
  String text, {
  String what = 'The text',
}) async {
  await Clipboard.setData(ClipboardData(text: text));
  if (context.mounted) showMessage(context, '$what was copied.');
}

/// A YYYY-MM-DD field. [error] is shown under it.
class DayField extends StatelessWidget {
  const DayField({
    required this.controller,
    required this.label,
    this.error,
    this.onChanged,
    super.key,
  });

  final TextEditingController controller;
  final String label;
  final String? error;
  final ValueChanged<String>? onChanged;

  @override
  Widget build(BuildContext context) => TextField(
    controller: controller,
    keyboardType: TextInputType.datetime,
    onChanged: onChanged,
    decoration: InputDecoration(
      labelText: label,
      hintText: 'YYYY-MM-DD',
      errorText: error,
    ),
  );
}

/// Null when [text] is a real day; otherwise what is wrong.
String? dayError(String text) => Day.tryParse(text) == null
    ? 'Type the date as YYYY-MM-DD, e.g. 2026-12-20 ("${text.trim()}" is not '
          'a date).'
    : null;

/// A small labelled chip that warns, e.g. "Check current rules".
class WarnChip extends StatelessWidget {
  const WarnChip(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: c.tertiaryContainer,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        text,
        style: TextStyle(color: c.onTertiaryContainer, fontSize: 13),
      ),
    );
  }
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 20, 4, 6),
    child: Text(text, style: Theme.of(context).textTheme.titleMedium),
  );
}

/// A banner for something the user must know before trusting the screen.
class AlertBanner extends StatelessWidget {
  const AlertBanner(this.text, {this.action, super.key});
  final String text;
  final Widget? action;
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Card(
      color: c.errorContainer,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(text, style: TextStyle(color: c.onErrorContainer)),
            ?action,
          ],
        ),
      ),
    );
  }
}
