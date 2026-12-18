import 'package:book_manager/constants/app_strings.dart';
import 'package:book_manager/models/book.dart';

/// 1ページあたりの厚さ（mm）
///
/// 本の紙1枚（2ページ分）は文庫・単行本でおよそ 0.08〜0.12mm。
/// 表紙の厚さも含めた目安として 0.05mm とする（300ページで 1.5cm）。
const double millimetersPerPage = 0.05;

/// 本を積み上げた高さ
class StackedHeight {
  const StackedHeight({
    required this.totalPages,
    required this.countedBooks,
    required this.missingPagesBooks,
  });

  /// 本の一覧から計算する（総ページ数が入っていない本は数えない）
  factory StackedHeight.of(Iterable<Book> books) {
    var pages = 0;
    var counted = 0;
    var missing = 0;
    for (final book in books) {
      final totalPages = book.totalPages;
      if (totalPages == null) {
        missing++;
      } else {
        pages += totalPages;
        counted++;
      }
    }
    return StackedHeight(
      totalPages: pages,
      countedBooks: counted,
      missingPagesBooks: missing,
    );
  }

  /// 数えた本の総ページ数の合計
  final int totalPages;

  /// 総ページ数が入っていて、高さに含めた本の冊数
  final int countedBooks;

  /// 総ページ数が入っていないため、高さに含めなかった本の冊数
  final int missingPagesBooks;

  /// 高さ（mm）
  double get millimeters => totalPages * millimetersPerPage;

  @override
  bool operator ==(Object other) {
    return other is StackedHeight &&
        other.totalPages == totalPages &&
        other.countedBooks == countedBooks &&
        other.missingPagesBooks == missingPagesBooks;
  }

  @override
  int get hashCode => Object.hash(totalPages, countedBooks, missingPagesBooks);

  @override
  String toString() =>
      'StackedHeight($totalPages pages, $countedBooks books, '
      '$missingPagesBooks missing)';
}

/// 統計画面に出す3つの高さ
class StackedHeightSummary {
  const StackedHeightSummary({
    required this.completed,
    required this.tsundoku,
    required this.completedThisYear,
  });

  /// 本の一覧から集計する
  ///
  /// [now] の年に読了した本を「今年の分」とする。読了の本の今の状態から数えるため、
  /// 再読する前の読了（読書履歴）は含まない。
  factory StackedHeightSummary.of(List<Book> books, {required DateTime now}) {
    final completed = books.where((b) => b.status == ReadingStatus.completed);
    return StackedHeightSummary(
      completed: StackedHeight.of(completed),
      tsundoku: StackedHeight.of(
        books.where((b) => b.status == ReadingStatus.tsundoku),
      ),
      completedThisYear: StackedHeight.of(
        completed.where((b) => b.completedAt?.year == now.year),
      ),
    );
  }

  /// 読了した本
  final StackedHeight completed;

  /// 積読の本
  final StackedHeight tsundoku;

  /// 今年読了した本
  final StackedHeight completedThisYear;

  /// 読了・積読のどちらにも総ページ数の入った本が無い
  bool get isEmpty => completed.countedBooks == 0 && tsundoku.countedBooks == 0;
}

/// 高さをくらべる身近なもの（低い順）
enum HeightLandmark {
  bunkobon(15),
  petBottle(200),
  child(1200),
  adult(1700),
  giraffe(5000),
  house(10000),
  greatBuddha(15000),
  tokyoTower(333000),
  skytree(634000),
  mountFuji(3776000);

  const HeightLandmark(this.millimeters);

  /// 高さ（mm）
  final double millimeters;

  /// 表示名（例: 「キリン（約5m）」）
  String get label {
    switch (this) {
      case HeightLandmark.bunkobon:
        return AppStrings.landmarkBunkobon;
      case HeightLandmark.petBottle:
        return AppStrings.landmarkPetBottle;
      case HeightLandmark.child:
        return AppStrings.landmarkChild;
      case HeightLandmark.adult:
        return AppStrings.landmarkAdult;
      case HeightLandmark.giraffe:
        return AppStrings.landmarkGiraffe;
      case HeightLandmark.house:
        return AppStrings.landmarkHouse;
      case HeightLandmark.greatBuddha:
        return AppStrings.landmarkGreatBuddha;
      case HeightLandmark.tokyoTower:
        return AppStrings.landmarkTokyoTower;
      case HeightLandmark.skytree:
        return AppStrings.landmarkSkytree;
      case HeightLandmark.mountFuji:
        return AppStrings.landmarkMountFuji;
    }
  }

  /// [millimeters] の高さで超えた（同じ高さを含む）もののうち、いちばん高いもの
  ///
  /// どれにも届いていなければ null。
  static HeightLandmark? reachedBy(double millimeters) {
    HeightLandmark? reached;
    for (final landmark in values) {
      if (millimeters >= landmark.millimeters) {
        reached = landmark;
      }
    }
    return reached;
  }

  /// [millimeters] の高さでまだ届いていないもののうち、いちばん低いもの（次の目標）
  ///
  /// 全て超えていれば null。
  static HeightLandmark? nextAbove(double millimeters) {
    for (final landmark in values) {
      if (millimeters < landmark.millimeters) {
        return landmark;
      }
    }
    return null;
  }
}

/// 高さを大きさに合わせた単位で表す（例: 「45.2cm」「1.86m」「1.2km」）
String formatHeight(double millimeters) {
  // 丸めた結果で単位を決める（99.96cm を「100.0cm」にしない）
  final centimeters = (millimeters / 10 * 10).roundToDouble() / 10;
  if (centimeters < 100) {
    return AppStrings.heightCentimeters(centimeters.toStringAsFixed(1));
  }
  final meters = (millimeters / 1000 * 100).roundToDouble() / 100;
  if (meters < 1000) {
    return AppStrings.heightMeters(meters.toStringAsFixed(2));
  }
  final kilometers = millimeters / 1000000;
  return AppStrings.heightKilometers(kilometers.toStringAsFixed(1));
}

/// 倍率を表す（10倍未満は小数1桁、それ以上は整数。例: 「1.3」「12」）
String formatTimes(double times) {
  return times < 10 ? times.toStringAsFixed(1) : times.round().toString();
}
