import 'dart:convert';
import 'dart:io';

import 'package:lm_app/lm_app.dart';
import 'package:path_provider/path_provider.dart';

/// Opens the store of this platform.
Future<JsonStore> openJsonStore() async {
  final base = await getApplicationSupportDirectory();
  return FileJsonStore(Directory('${base.path}/hammasir'));
}

/// One small JSON file per document in the app's private folder.
///
/// A write goes to a temporary file first and is then renamed over the old
/// one, so a crash in the middle leaves the old document, not half of a new
/// one. A file that cannot be read is set aside (not deleted) and the
/// document opens as missing.
class FileJsonStore implements JsonStore {
  FileJsonStore(this._directory);

  final Directory _directory;

  /// Per document: the end of the last operation, so operations on one
  /// document never overlap.
  final Map<String, Future<void>> _tails = {};

  File _file(String name) {
    if (!RegExp(r'^[a-z0-9_]+$').hasMatch(name)) {
      throw ArgumentError.value(name, 'name', 'not a plain document name');
    }
    return File('${_directory.path}/$name.json');
  }

  Future<T> _inTurn<T>(String name, Future<T> Function() task) {
    final previous = _tails[name] ?? Future<void>.value();
    final result = previous.then((_) => task());
    _tails[name] = result.then<void>((_) {}, onError: (Object _) {});
    return result;
  }

  @override
  Future<Object?> read(String name) => _inTurn(name, () async {
    final file = _file(name);
    try {
      if (!file.existsSync()) return null;
      return jsonDecode(await file.readAsString());
    } on FormatException {
      await _setAside(file);
      return null;
    } on FileSystemException {
      return null;
    }
  });

  @override
  Future<void> write(String name, Object? value) => _inTurn(name, () async {
    final file = _file(name);
    await _directory.create(recursive: true);
    final temporary = File('${file.path}.tmp');
    await temporary.writeAsString(jsonEncode(value), flush: true);
    await temporary.rename(file.path);
  });

  @override
  Future<void> delete(String name) => _inTurn(name, () async {
    final file = _file(name);
    try {
      if (file.existsSync()) await file.delete();
    } on FileSystemException {
      // Already gone.
    }
  });

  Future<void> _setAside(File file) async {
    try {
      await file.rename('${file.path}.unreadable');
    } on FileSystemException {
      // Leaving it in place is fine; the next write replaces it.
    }
  }
}
