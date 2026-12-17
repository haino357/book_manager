import 'package:book_manager/models/book.dart';
import 'package:material_ui/material_ui.dart';

/// 読書ステータスの表示色（一覧カード・統計画面で共通）
extension ReadingStatusColor on ReadingStatus {
  Color get color {
    switch (this) {
      case ReadingStatus.wishlist:
        return Colors.grey;
      case ReadingStatus.tsundoku:
        return Colors.orange;
      case ReadingStatus.reading:
        return Colors.blue;
      case ReadingStatus.completed:
        return Colors.green;
    }
  }
}
