import 'dart:async';
import 'dart:io';

import 'package:book_manager/models/book.dart';
import 'package:book_manager/providers/books_provider.dart';
import 'package:book_manager/providers/clock_provider.dart';
import 'package:book_manager/providers/cover_image_provider.dart';
import 'package:book_manager/providers/home_widget_provider.dart';
import 'package:book_manager/providers/reading_log_provider.dart';
import 'package:book_manager/repositories/reading_log_repository.dart';
import 'package:book_manager/services/home_widget_service.dart';
import 'package:book_manager/services/image_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

/// 呼ばれた内容を覚えるだけのサービス（端末のウィジェットに触れない）
class FakeHomeWidgetService extends HomeWidgetService {
  FakeHomeWidgetService({this.supported = true});

  final bool supported;
  final saved = <Map<String, Object>>[];
  final covers = <String?>[];
  var updates = 0;
  final scheduled = <List<DateTime>>[];
  final launches = StreamController<String>.broadcast();

  @override
  bool get isSupported => supported;

  @override
  Future<void> saveData(Map<String, Object> data) async => saved.add(data);

  @override
  Future<void> saveCover({String? url, File? file}) async =>
      covers.add(file?.path ?? url);

  @override
  Future<void> update() async => updates++;

  @override
  Future<void> scheduleUpdates(List<DateTime> times) async =>
      scheduled.add(times);

  @override
  Stream<String> bookLaunches() => launches.stream;

  Future<void> close() => launches.close();
}

class _FakeBooksNotifier extends BooksNotifier {
  _FakeBooksNotifier(this.books);
  List<Book> books;

  @override
  Future<List<Book>> build() async => books;
}

class _FakeReadingLogRepository extends ReadingLogRepository {
  _FakeReadingLogRepository(this.dates);
  List<DateTime> dates;

  @override
  Future<List<DateTime>> getReadDates() async => dates;
}

Book _reading(
  String id, {
  String? coverUrl,
  String? coverImage,
  int? currentPage,
}) => Book(
  id: id,
  title: '本$id',
  author: '',
  status: ReadingStatus.reading,
  createdAt: DateTime(2026),
  coverUrl: coverUrl,
  coverImage: coverImage,
  currentPage: currentPage,
);

/// 表紙の写真を置くフォルダの親（テストのあいだ使う一時フォルダ）
final _coverBase = Directory.systemTemp.createTempSync('widget_covers');

void main() {
  tearDownAll(() => _coverBase.deleteSync(recursive: true));

  late FakeHomeWidgetService service;
  late _FakeBooksNotifier books;
  late _FakeReadingLogRepository logs;
  late ProviderContainer container;
  late HomeWidgetSync sync;

  void setUpContainer({bool supported = true}) {
    service = FakeHomeWidgetService(supported: supported);
    addTearDown(service.close);
    books = _FakeBooksNotifier([_reading('a', coverUrl: 'https://x/a.jpg')]);
    logs = _FakeReadingLogRepository([
      DateTime(2026, 12, 17),
      DateTime(2026, 12, 18),
      DateTime(2026, 12, 19),
    ]);
    container = ProviderContainer(
      overrides: [
        homeWidgetServiceProvider.overrideWithValue(service),
        booksProvider.overrideWith(() => books),
        readingLogRepositoryProvider.overrideWithValue(logs),
        coverImageStorageProvider.overrideWithValue(
          CoverImageStorage(baseDirectory: () async => _coverBase),
        ),
        clockProvider.overrideWithValue(() => DateTime(2026, 12, 19, 21, 30)),
      ],
    );
    addTearDown(container.dispose);
    sync = container.read(homeWidgetSyncProvider);
  }

  test('本と読書記録からウィジェットの情報を作って描き直し、日付が変わる時刻に描き直しを予約する', () async {
    setUpContainer();

    await sync.sync();

    expect(service.saved.single['book_id'], 'a');
    expect(service.saved.single['streak_days'], 3);
    expect(service.saved.single['last_read_date'], '2026-12-19');
    expect(service.covers, ['https://x/a.jpg']);
    expect(service.updates, 1);
    expect(service.scheduled.single, [
      DateTime(2026, 12, 20, 0, 0, 5),
      DateTime(2026, 12, 21, 0, 0, 5),
      DateTime(2026, 12, 22, 0, 0, 5),
    ]);
  });

  test('何も変わっていなければ描き直さず、表紙が変わったときだけ表紙を保存し直す', () async {
    setUpContainer();
    await sync.sync();

    await sync.sync();
    expect(service.updates, 1);

    books.books = [_reading('a', coverUrl: 'https://x/a.jpg', currentPage: 10)];
    container.invalidate(booksProvider);
    await sync.sync();
    expect(service.updates, 2);
    expect(service.covers, ['https://x/a.jpg']);

    books.books = [_reading('b')];
    container.invalidate(booksProvider);
    await sync.sync();
    expect(service.covers, ['https://x/a.jpg', null]);
  });

  test('表紙の写真を付けた本は、URL より優先してその写真のファイルを表紙にする', () async {
    setUpContainer();
    await sync.sync();

    books.books = [
      _reading('a', coverUrl: 'https://x/a.jpg', coverImage: 'photo.jpg'),
    ];
    container.invalidate(booksProvider);
    await sync.sync();

    expect(service.covers, [
      'https://x/a.jpg',
      '${_coverBase.path}/cover_images/photo.jpg',
    ]);
  });

  test('作り直しの途中で呼ばれたら、終わってからもう一度だけ作り直す', () async {
    setUpContainer();

    final first = sync.sync();
    unawaited(sync.sync());
    unawaited(sync.sync());
    await first;

    expect(service.scheduled, hasLength(2));
  });

  test('ウィジェットを使えない端末では何もしない', () async {
    setUpContainer(supported: false);

    await sync.sync();

    expect(service.saved, isEmpty);
    expect(service.scheduled, isEmpty);
  });
}
