import 'package:book_manager/models/book.dart';
import 'package:material_ui/material_ui.dart';

/// 読書ステータスを選ぶボタンの列
///
/// 狭い所では、選んだ印（チェック）を出さずに文字の場所を空け、「未購入」などが途中で
/// 折り返さないようにする（選んでいるものは背景の色で分かる）。
class ReadingStatusSelector extends StatelessWidget {
  const ReadingStatusSelector({
    super.key,
    required this.selected,
    required this.onChanged,
  });

  final ReadingStatus selected;
  final ValueChanged<ReadingStatus> onChanged;

  /// これより狭いと、チェックと3文字が1つのボタンに並ばない
  static const _checkIconMinWidth = 400.0;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) => SegmentedButton<ReadingStatus>(
        showSelectedIcon: constraints.maxWidth >= _checkIconMinWidth,
        segments: [
          for (final status in ReadingStatus.values)
            ButtonSegment(
              value: status,
              // 文字を大きくする設定のときも、折り返さずに縮めて収める
              label: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(status.displayName, maxLines: 1),
              ),
            ),
        ],
        selected: {selected},
        onSelectionChanged: (selection) => onChanged(selection.first),
      ),
    );
  }
}
