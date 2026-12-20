import 'dart:io';

import 'package:book_manager/models/book.dart';
import 'package:book_manager/providers/cover_image_provider.dart';
import 'package:book_manager/widgets/book_cover_image.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

Book _book({String? coverImage, String? coverUrl}) => Book(
  id: 'b',
  title: 'こころ',
  author: '',
  status: ReadingStatus.tsundoku,
  createdAt: DateTime(2026),
  coverImage: coverImage,
  coverUrl: coverUrl,
);

void main() {
  late Directory dir;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('covers');
  });

  tearDown(() async {
    await dir.delete(recursive: true);
  });

  Future<void> pump(WidgetTester tester, Book book) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          coverImageDirectoryProvider.overrideWith((ref) async => dir),
        ],
        child: MaterialApp(
          home: SizedBox(
            width: 100,
            height: 150,
            child: BookCoverImage(book: book),
          ),
        ),
      ),
    );
    await tester.pump();
  }

  testWidgets('表紙の写真があれば、URL より優先してアプリのフォルダの写真を出す', (tester) async {
    await pump(tester, _book(coverImage: 'c.jpg', coverUrl: 'https://x/c.jpg'));

    final image = tester.widget<Image>(find.byType(Image));
    expect(image.image, isA<FileImage>());
    expect((image.image as FileImage).file.path, p.join(dir.path, 'c.jpg'));
  });

  testWidgets('表紙の写真が無ければ URL の画像を出す', (tester) async {
    await pump(tester, _book(coverUrl: 'https://x/c.jpg'));

    final image = tester.widget<Image>(find.byType(Image));
    expect(image.image, isA<NetworkImage>());
  });

  testWidgets('どちらも無ければ本のアイコンを出す', (tester) async {
    await pump(tester, _book());

    expect(find.byType(Image), findsNothing);
    expect(find.byIcon(Icons.menu_book), findsOneWidget);
  });
}
