import 'package:book_manager/constants/app_strings.dart';
import 'package:book_manager/providers/shelf_settings_provider.dart';
import 'package:material_ui/material_ui.dart';

/// 本棚の表示方法の名前とアイコン
extension ShelfLayoutDisplay on ShelfLayout {
  String get label {
    switch (this) {
      case ShelfLayout.largeGrid:
        return AppStrings.shelfLayoutLargeGrid;
      case ShelfLayout.smallGrid:
        return AppStrings.shelfLayoutSmallGrid;
      case ShelfLayout.list:
        return AppStrings.shelfLayoutList;
    }
  }

  IconData get icon {
    switch (this) {
      case ShelfLayout.largeGrid:
        return Icons.grid_view;
      case ShelfLayout.smallGrid:
        return Icons.apps;
      case ShelfLayout.list:
        return Icons.view_list;
    }
  }
}
