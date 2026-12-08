import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hammasir/platform/json_store_io.dart';

void main() {
  late Directory root;
  late FileJsonStore store;

  setUp(() {
    root = Directory.systemTemp.createTempSync('hammasir_store_test');
    store = FileJsonStore(Directory('${root.path}/data'));
  });

  tearDown(() => root.deleteSync(recursive: true));

  File fileOf(String name) => File('${root.path}/data/$name.json');

  test('a document that was never written reads as missing', () async {
    expect(await store.read('people'), isNull);
  });

  test('what is written is read back, also by a new store', () async {
    await store.write('people', {
      'v': 1,
      'names': ['سارا', 'Ali'],
    });

    final again = FileJsonStore(Directory('${root.path}/data'));
    expect(await again.read('people'), {
      'v': 1,
      'names': ['سارا', 'Ali'],
    });
  });

  test('the last of many writes wins and no temporary file stays', () async {
    final writes = [
      for (var i = 0; i < 50; i++) store.write('settings', {'n': i}),
    ];
    await Future.wait(writes);

    expect(await store.read('settings'), {'n': 49});
    final names = Directory('${root.path}/data')
        .listSync()
        .map((e) => e.uri.pathSegments.last)
        .toList();
    expect(names, ['settings.json']);
  });

  test(
    'a damaged file is set aside, not deleted, and reads as missing',
    () async {
      await store.write('people', {'v': 1});
      fileOf('people').writeAsStringSync('{"v": 1, "names": [');

      expect(await store.read('people'), isNull);
      expect(fileOf('people').existsSync(), isFalse);
      expect(
        File('${fileOf('people').path}.unreadable').readAsStringSync(),
        '{"v": 1, "names": [',
      );

      // The next write starts a good document again.
      await store.write('people', {'v': 1});
      expect(await store.read('people'), {'v': 1});
    },
  );

  test('delete removes the document; deleting twice is fine', () async {
    await store.write('people', {'v': 1});
    await store.delete('people');
    await store.delete('people');

    expect(await store.read('people'), isNull);
  });

  test('a name that could leave the folder is refused', () {
    expect(() => store.read('../outside'), throwsArgumentError);
    expect(() => store.write('a/b', 1), throwsArgumentError);
  });

  test('a failed write does not block the ones after it', () async {
    // A folder where the document should be makes the rename fail.
    Directory('${root.path}/data/settings.json').createSync(recursive: true);
    await expectLater(
      store.write('settings', {'n': 1}),
      throwsA(isA<FileSystemException>()),
    );

    Directory('${root.path}/data/settings.json').deleteSync();
    await store.write('settings', {'n': 2});
    expect(await store.read('settings'), {'n': 2});
  });
}
