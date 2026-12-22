import 'dart:async';

import 'package:book_manager/constants/app_strings.dart';
import 'package:book_manager/models/book.dart';
import 'package:book_manager/utils/breakpoints.dart';
import 'package:book_manager/utils/reading_status_color.dart';
import 'package:book_manager/widgets/readable_width.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:material_ui/material_ui.dart';

/// 使い方の1ページ分
class TutorialPage {
  const TutorialPage({
    required this.icon,
    required this.title,
    required this.body,
    this.showStatuses = false,
  });

  final IconData icon;
  final String title;
  final String body;

  /// 4つのステータスを色付きで並べて見せるか
  final bool showStatuses;
}

/// 使い方のページ（上から順に表示する）
const tutorialPages = [
  TutorialPage(
    icon: Icons.auto_stories_outlined,
    title: AppStrings.tutorialWelcomeTitle,
    body: AppStrings.tutorialWelcomeBody,
  ),
  TutorialPage(
    icon: Icons.qr_code_scanner,
    title: AppStrings.tutorialAddTitle,
    body: AppStrings.tutorialAddBody,
  ),
  TutorialPage(
    icon: Icons.swap_horiz,
    title: AppStrings.tutorialStatusTitle,
    body: AppStrings.tutorialStatusBody,
    showStatuses: true,
  ),
  TutorialPage(
    icon: Icons.calendar_month_outlined,
    title: AppStrings.tutorialRecordTitle,
    body: AppStrings.tutorialRecordBody,
  ),
  TutorialPage(
    icon: Icons.sell_outlined,
    title: AppStrings.tutorialOrganizeTitle,
    body: AppStrings.tutorialOrganizeBody,
  ),
  TutorialPage(
    icon: Icons.phone_iphone,
    title: AppStrings.tutorialDataTitle,
    body: AppStrings.tutorialDataBody,
  ),
];

/// 使い方（チュートリアル）の画面
///
/// 横にめくって読み、最後のページの「はじめる」か、右上の「スキップ」で [onFinished] を呼ぶ。
class TutorialScreen extends HookWidget {
  const TutorialScreen({super.key, required this.onFinished});

  /// 見終えたとき（スキップを含む）
  final VoidCallback onFinished;

  @override
  Widget build(BuildContext context) {
    final controller = usePageController();
    final page = useState(0);
    final isLast = page.value == tutorialPages.length - 1;
    final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Align(
              alignment: Alignment.centerRight,
              child: Padding(
                padding: const EdgeInsets.all(8),
                // 最後のページでは「はじめる」と同じなので出さない（高さは保つ）
                child: Visibility(
                  visible: !isLast,
                  maintainSize: true,
                  maintainAnimation: true,
                  maintainState: true,
                  child: TextButton(
                    onPressed: onFinished,
                    child: const Text(AppStrings.tutorialSkip),
                  ),
                ),
              ),
            ),
            Expanded(
              child: PageView(
                controller: controller,
                onPageChanged: (index) => page.value = index,
                children: [
                  for (final tutorialPage in tutorialPages)
                    _TutorialPageView(page: tutorialPage),
                ],
              ),
            ),
            _PageDots(count: tutorialPages.length, current: page.value),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: Breakpoints.readableWidth,
                ),
                child: SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(52),
                    ),
                    onPressed: isLast
                        ? onFinished
                        : () => unawaited(
                            controller.nextPage(
                              duration: const Duration(milliseconds: 300),
                              curve: Curves.easeOut,
                            ),
                          ),
                    child: Text(
                      isLast
                          ? AppStrings.tutorialStart
                          : AppStrings.tutorialNext,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
      backgroundColor: colorScheme.surface,
    );
  }
}

/// 1ページ分の表示（大きなアイコン・見出し・説明）
class _TutorialPageView extends StatelessWidget {
  const _TutorialPageView({required this.page});

  final TutorialPage page;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    return ReadableWidth(
      builder: (context, margin) => SingleChildScrollView(
        padding:
            margin + const EdgeInsets.symmetric(horizontal: 32, vertical: 16),
        child: Column(
          children: [
            const SizedBox(height: 24),
            Container(
              width: 140,
              height: 140,
              decoration: BoxDecoration(
                color: colorScheme.primaryContainer,
                shape: BoxShape.circle,
              ),
              child: Icon(
                page.icon,
                size: 72,
                color: colorScheme.onPrimaryContainer,
              ),
            ),
            const SizedBox(height: 40),
            Text(
              page.title,
              textAlign: TextAlign.center,
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              page.body,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyLarge?.copyWith(
                color: colorScheme.onSurfaceVariant,
                height: 1.6,
              ),
            ),
            if (page.showStatuses) ...[
              const SizedBox(height: 24),
              const _StatusFlow(),
            ],
          ],
        ),
      ),
    );
  }
}

/// 未購入 → 積読 → 読書中 → 読了 の流れ
class _StatusFlow extends StatelessWidget {
  const _StatusFlow();

  static const _order = [
    ReadingStatus.wishlist,
    ReadingStatus.tsundoku,
    ReadingStatus.reading,
    ReadingStatus.completed,
  ];

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 4,
      runSpacing: 8,
      children: [
        for (final (index, status) in _order.indexed) ...[
          if (index > 0)
            Icon(
              Icons.arrow_forward,
              size: 16,
              color: colorScheme.onSurfaceVariant,
            ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: status.color.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: status.color),
            ),
            child: Text(
              status.displayName,
              style: Theme.of(context).textTheme.labelLarge,
            ),
          ),
        ],
      ],
    );
  }
}

/// 今どのページかを示す点
class _PageDots extends StatelessWidget {
  const _PageDots({required this.count, required this.current});

  final int count;
  final int current;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Semantics(
      label: AppStrings.tutorialPageSemantics(current + 1, count),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          for (var i = 0; i < count; i++)
            AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              margin: const EdgeInsets.symmetric(horizontal: 4),
              width: i == current ? 20 : 8,
              height: 8,
              decoration: BoxDecoration(
                color: i == current
                    ? colorScheme.primary
                    : colorScheme.outlineVariant,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
        ],
      ),
    );
  }
}
