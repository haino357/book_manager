import 'package:book_manager/utils/app_logger.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late List<LogRecord> records;
  const log = AppLogger('Test');

  setUp(() {
    records = [];
    AppLogger.minLevel = LogLevel.debug;
    AppLogger.output = records.add;
  });

  tearDown(AppLogger.resetForTest);

  test('レベルとタグと内容を記録する', () {
    log
      ..debug('d')
      ..info('i')
      ..warning('w')
      ..error('e');

    expect(records.map((r) => (r.level, r.tag, r.message)), [
      (LogLevel.debug, 'Test', 'd'),
      (LogLevel.info, 'Test', 'i'),
      (LogLevel.warning, 'Test', 'w'),
      (LogLevel.error, 'Test', 'e'),
    ]);
  });

  test('minLevel より低いレベルは出さない（リリース版は warning 以上）', () {
    AppLogger.minLevel = LogLevel.warning;

    log
      ..debug('d')
      ..info('i')
      ..warning('w')
      ..error('e');

    expect(records.map((r) => r.level), [LogLevel.warning, LogLevel.error]);
  });

  test('例外とスタックトレースを一緒に残す', () {
    final stackTrace = StackTrace.current;
    log.error('保存に失敗', StateError('db closed'), stackTrace);

    final record = records.single;
    expect(record.error, isA<StateError>());
    expect(record.stackTrace, stackTrace);
  });

  test('format は時刻・レベル・タグ・内容・例外・スタックトレースを並べる', () {
    final record = LogRecord(
      level: LogLevel.warning,
      tag: 'BookSearch',
      message: '検索に失敗',
      time: DateTime(2026, 12, 18, 9, 5, 7, 42),
      error: 'timeout',
      stackTrace: StackTrace.fromString('#0 main'),
    );

    expect(
      record.format(),
      '09:05:07.042 [W] [BookSearch] 検索に失敗\n  timeout\n#0 main',
    );
  });

  test('例外が無ければ1行だけ', () {
    final record = LogRecord(
      level: LogLevel.info,
      tag: 'Database',
      message: 'データベースを開く（v12）',
      time: DateTime(2026, 12, 18, 23, 59, 59),
    );

    expect(record.format(), '23:59:59.000 [I] [Database] データベースを開く（v12）');
  });
}
