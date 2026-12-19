import 'dart:io';
import 'dart:typed_data';

import 'package:book_manager/services/memo_image_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

void main() {
  late Directory base;
  late MemoImageStorage storage;

  setUp(() async {
    base = await Directory.systemTemp.createTemp('memo_image_storage');
    storage = MemoImageStorage(baseDirectory: () async => base);
  });

  tearDown(() async {
    await base.delete(recursive: true);
  });

  Future<List<String>> names() async => [
    for (final entity in (await storage.directory()).listSync())
      p.basename(entity.path),
  ]..sort();

  Future<String> source(String name, List<int> bytes) async {
    final file = File(p.join(base.path, name));
    await file.writeAsBytes(bytes);
    return file.path;
  }

  test('アプリのフォルダの memo_images/ に、重ならない名前で写す', () async {
    final first = await storage.save(await source('photo.JPG', [1, 2]));
    final second = await storage.save(await source('photo2', [3]));

    expect((await storage.directory()).path, p.join(base.path, 'memo_images'));
    expect(first, endsWith('.jpg'));
    // 拡張子の無いファイルは .jpg にする
    expect(second, endsWith('.jpg'));
    expect(first, isNot(second));
    expect(await (await storage.fileOf(first)).readAsBytes(), [1, 2]);
  });

  test('ファイル名にフォルダが含まれていても、memo_images/ の中だけを使う', () async {
    final file = await storage.fileOf('../../evil.jpg');
    expect(p.dirname(file.path), (await storage.directory()).path);
  });

  test('書き込んだファイルを読める（無いファイルは飛ばす）', () async {
    await storage.writeAll({
      'a.jpg': Uint8List.fromList([1]),
      'b.jpg': Uint8List.fromList([2, 3]),
    });

    final read = await storage.readAll(['a.jpg', 'missing.jpg', 'b.jpg']);

    expect(read.keys, ['a.jpg', 'b.jpg']);
    expect(read['b.jpg'], [2, 3]);
  });

  test('使っていないファイルを消す（写したばかりでメモに付けていないものは残す）', () async {
    await storage.writeAll({
      'used.jpg': Uint8List.fromList([1]),
      'unused.jpg': Uint8List.fromList([2]),
    });
    final pending = await storage.save(await source('new.jpg', [3]));

    await storage.removeUnused({'used.jpg'});
    expect(await names(), ([pending, 'used.jpg']..sort()));

    // メモに付けたあとは、使っていなければ消す
    storage.markAttached([pending]);
    await storage.removeUnused({'used.jpg'});
    expect(await names(), ['used.jpg']);
  });
}
