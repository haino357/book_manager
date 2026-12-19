import 'dart:io';

import 'package:book_manager/constants/app_strings.dart';
import 'package:book_manager/models/memo_image.dart';
import 'package:book_manager/providers/book_memo_provider.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

/// 画像のファイルを表示する（読めなければ壊れた画像のアイコン）
class MemoImageFile extends StatelessWidget {
  const MemoImageFile({
    super.key,
    required this.file,
    this.fit = BoxFit.cover,
    this.cacheWidth,
  });

  final File file;
  final BoxFit fit;

  /// 一覧の小さな表示では縮めて読み込み、メモリを抑える
  final int? cacheWidth;

  @override
  Widget build(BuildContext context) {
    return Image.file(
      file,
      fit: fit,
      cacheWidth: cacheWidth,
      errorBuilder: (context, error, stackTrace) => ColoredBox(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        child: Center(
          child: Icon(
            Icons.broken_image_outlined,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
      ),
    );
  }
}

/// メモの一覧に出す画像のサムネイルの列（タップで全画面表示）
class MemoImageStrip extends ConsumerWidget {
  const MemoImageStrip({super.key, required this.images, this.size = 56});

  final List<MemoImage> images;
  final double size;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final directory = ref.watch(memoImageDirectoryProvider).value;
    if (images.isEmpty || directory == null) {
      return const SizedBox.shrink();
    }
    final files = [
      for (final image in images) File(p.join(directory.path, image.fileName)),
    ];
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final (index, file) in files.indexed)
          Semantics(
            button: true,
            label: AppStrings.memoImageOpen(index + 1),
            child: InkWell(
              borderRadius: BorderRadius.circular(6),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  fullscreenDialog: true,
                  builder: (_) =>
                      MemoImageViewer(files: files, initialIndex: index),
                ),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: SizedBox.square(
                  dimension: size,
                  child: MemoImageFile(
                    file: file,
                    cacheWidth: (size * 3).round(),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// 画像の全画面表示（左右にめくれ、ピンチで拡大・縮小できる）
///
/// 写真の上に重ねる表示なので、テーマに関係なく黒の背景・白の文字にする。
class MemoImageViewer extends StatefulWidget {
  const MemoImageViewer({
    super.key,
    required this.files,
    this.initialIndex = 0,
  });

  final List<File> files;
  final int initialIndex;

  @override
  State<MemoImageViewer> createState() => _MemoImageViewerState();
}

class _MemoImageViewerState extends State<MemoImageViewer> {
  late final _controller = PageController(initialPage: widget.initialIndex);
  late int _index = widget.initialIndex;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        leading: IconButton(
          icon: const Icon(Icons.close),
          tooltip: AppStrings.close,
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: widget.files.length > 1
            ? Text(
                AppStrings.memoImagePosition(_index + 1, widget.files.length),
              )
            : null,
        centerTitle: true,
      ),
      body: PageView.builder(
        controller: _controller,
        itemCount: widget.files.length,
        onPageChanged: (index) => setState(() => _index = index),
        itemBuilder: (context, index) => InteractiveViewer(
          maxScale: 5,
          child: Center(
            child: MemoImageFile(
              file: widget.files[index],
              fit: BoxFit.contain,
            ),
          ),
        ),
      ),
    );
  }
}
