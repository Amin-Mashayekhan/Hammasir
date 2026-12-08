import 'dart:convert';

import 'package:lm_app/lm_app.dart';
import 'package:web/web.dart' as web;

/// Opens the store of this platform.
Future<JsonStore> openJsonStore() async => const BrowserJsonStore();

/// One `localStorage` entry per document. The browser keeps it until the
/// user clears the site's data.
class BrowserJsonStore implements JsonStore {
  const BrowserJsonStore();

  static const String _prefix = 'hammasir.doc.';

  @override
  Future<Object?> read(String name) async {
    final text = web.window.localStorage.getItem('$_prefix$name');
    if (text == null) return null;
    try {
      return jsonDecode(text);
    } on FormatException {
      return null;
    }
  }

  @override
  Future<void> write(String name, Object? value) async {
    // Throws when the browser refuses (storage full or switched off); the
    // caller's queue reports it.
    web.window.localStorage.setItem('$_prefix$name', jsonEncode(value));
  }

  @override
  Future<void> delete(String name) async {
    web.window.localStorage.removeItem('$_prefix$name');
  }
}
