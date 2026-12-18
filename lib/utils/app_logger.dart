import 'package:flutter/foundation.dart';

/// ログの重要度
enum LogLevel {
  /// 開発中の調査用の細かい情報
  debug('D'),

  /// 操作や処理の流れ（DB を開いた、本を保存した、など）
  info('I'),

  /// 想定内だが気にしておきたいこと（API がエラーを返した、など）
  warning('W'),

  /// 失敗（例外とスタックトレースを一緒に残す）
  error('E');

  const LogLevel(this.mark);

  /// ログの行の先頭に付ける1文字
  final String mark;
}

/// 1件のログ
class LogRecord {
  const LogRecord({
    required this.level,
    required this.tag,
    required this.message,
    required this.time,
    this.error,
    this.stackTrace,
  });

  final LogLevel level;

  /// どこで出したログか（例: Database、BookSearch）
  final String tag;
  final String message;
  final DateTime time;
  final Object? error;
  final StackTrace? stackTrace;

  /// コンソールに出す形（例: `12:34:56.789 [W] [BookSearch] 検索に失敗`）
  String format() {
    final buffer = StringBuffer()
      ..write(_time(time))
      ..write(' [${level.mark}] [$tag] ')
      ..write(message);
    if (error != null) {
      buffer.write('\n  $error');
    }
    if (stackTrace != null) {
      buffer.write('\n$stackTrace');
    }
    return buffer.toString();
  }

  static String _time(DateTime time) =>
      '${_two(time.hour)}:${_two(time.minute)}:${_two(time.second)}.'
      '${time.millisecond.toString().padLeft(3, '0')}';

  static String _two(int value) => value.toString().padLeft(2, '0');
}

/// アプリのログ
///
/// 使い方: `const _log = AppLogger('BookSearch');` を置き、`_log.info('…')` のように書く。
/// - デバッグ版は全てのレベル、リリース版は warning 以上だけを出す
/// - 出力は debugPrint（`print` は使わない）
/// - API キーなどの秘密や、メモの本文などの個人の内容はログに書かないこと
class AppLogger {
  const AppLogger(this.tag);

  /// どこで出したログか
  final String tag;

  /// これより低いレベルのログは出さない
  static LogLevel minLevel = kReleaseMode ? LogLevel.warning : LogLevel.debug;

  /// ログの出し先（テストで差し替える）
  static void Function(LogRecord record) output = _printRecord;

  /// 出し先を最初の状態（debugPrint）に戻す
  @visibleForTesting
  static void resetForTest() {
    minLevel = kReleaseMode ? LogLevel.warning : LogLevel.debug;
    output = _printRecord;
  }

  void debug(String message) => _log(LogLevel.debug, message);

  void info(String message) => _log(LogLevel.info, message);

  void warning(String message, [Object? error, StackTrace? stackTrace]) =>
      _log(LogLevel.warning, message, error, stackTrace);

  void error(String message, [Object? error, StackTrace? stackTrace]) =>
      _log(LogLevel.error, message, error, stackTrace);

  void _log(
    LogLevel level,
    String message, [
    Object? error,
    StackTrace? stackTrace,
  ]) {
    if (level.index < minLevel.index) {
      return;
    }
    output(
      LogRecord(
        level: level,
        tag: tag,
        message: message,
        time: DateTime.now(),
        error: error,
        stackTrace: stackTrace,
      ),
    );
  }

  static void _printRecord(LogRecord record) => debugPrint(record.format());
}
