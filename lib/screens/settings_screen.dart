import 'dart:async';

import 'package:book_manager/constants/app_strings.dart';
import 'package:book_manager/providers/auto_reading_log_provider.dart';
import 'package:book_manager/providers/package_info_provider.dart';
import 'package:book_manager/providers/reading_reminder_provider.dart';
import 'package:book_manager/providers/shelf_settings_provider.dart';
import 'package:book_manager/providers/theme_mode_provider.dart';
import 'package:book_manager/providers/url_launcher_provider.dart';
import 'package:book_manager/screens/reading_schedule_screen.dart';
import 'package:book_manager/screens/tag_management_screen.dart';
import 'package:book_manager/screens/tutorial_screen.dart';
import 'package:book_manager/utils/app_environment.dart';
import 'package:book_manager/utils/app_logger.dart';
import 'package:book_manager/utils/app_urls.dart';
import 'package:book_manager/utils/shelf_layout_display.dart';
import 'package:book_manager/widgets/backup_tiles.dart';
import 'package:book_manager/widgets/readable_width.dart';
import 'package:book_manager/widgets/reading_reminder_tiles.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';

const _log = AppLogger('Settings');

/// 設定画面
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  static const String _appName = AppStrings.appTitle;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final packageInfoAsync = ref.watch(packageInfoProvider);
    final version = packageInfoAsync.when(
      data: (info) => info.version,
      loading: () => '',
      error: (error, stackTrace) => AppStrings.versionFetchFailed,
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text(AppStrings.navSettings),
        centerTitle: true,
      ),
      body: ReadableWidth(
        builder: (context, margin) => ListView(
          padding:
              margin +
              EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom),
          children: [
            // 表示セクション
            const _SectionHeader(title: AppStrings.display),
            const _ThemeModeTile(),
            const _ShelfLayoutTile(),
            const _GroupSeriesTile(),

            // 本の整理セクション
            const _SectionHeader(title: AppStrings.organizeBooks),
            const _AutoReadingLogTile(),
            ListTile(
              leading: const Icon(Icons.sell_outlined),
              title: const Text(AppStrings.tagManagement),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => unawaited(
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (context) => const TagManagementScreen(),
                  ),
                ),
              ),
            ),

            // 通知セクション（通知を使えない環境では出さない）
            if (ref.watch(localNotificationServiceProvider).isSupported) ...[
              const _SectionHeader(title: AppStrings.notificationSection),
              const NotificationSettingsTiles(),
              ListTile(
                leading: const Icon(Icons.event_note_outlined),
                title: const Text(AppStrings.readingSchedule),
                subtitle: const Text(AppStrings.readingScheduleDescription),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => unawaited(
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (context) => const ReadingScheduleScreen(),
                    ),
                  ),
                ),
              ),
            ],

            // データセクション（端末移行用のバックアップ）
            const _SectionHeader(title: AppStrings.dataSection),
            const BackupTiles(),

            // アプリ情報セクション
            const _SectionHeader(title: AppStrings.appInfo),
            const ListTile(
              leading: Icon(Icons.info_outline),
              title: Text(AppStrings.appName),
              subtitle: Text(AppStrings.appFullName),
            ),
            ListTile(
              leading: const Icon(Icons.new_releases_outlined),
              title: const Text(AppStrings.version),
              subtitle: Text(
                AppEnvironment.current.isDev
                    ? AppStrings.versionForDev(version)
                    : version,
              ),
            ),
            ListTile(
              leading: const Icon(Icons.description_outlined),
              title: const Text(AppStrings.license),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => showLicensePage(
                context: context,
                applicationName: _appName,
                applicationVersion: version,
              ),
            ),

            // サポートセクション
            const _SectionHeader(title: AppStrings.support),
            ListTile(
              leading: const Icon(Icons.school_outlined),
              title: const Text(AppStrings.showTutorial),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => unawaited(
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    fullscreenDialog: true,
                    builder: (context) => TutorialScreen(
                      onFinished: () => Navigator.of(context).pop(),
                    ),
                  ),
                ),
              ),
            ),
            _LinkTile(
              icon: Icons.privacy_tip_outlined,
              title: AppStrings.privacyPolicy,
              uri: AppUrls.privacyPolicy,
            ),
            _LinkTile(
              icon: Icons.gavel_outlined,
              title: AppStrings.termsOfService,
              uri: AppUrls.termsOfService,
            ),
            _LinkTile(
              icon: Icons.public,
              title: AppStrings.appIntroPage,
              uri: AppUrls.website,
            ),
            _LinkTile(
              icon: Icons.mail_outline,
              title: AppStrings.contact,
              uri: AppUrls.support,
            ),
          ],
        ),
      ),
    );
  }
}

/// 本棚の表示方法（大きく / 小さく / リスト）
class _ShelfLayoutTile extends ConsumerWidget {
  const _ShelfLayoutTile();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final layout = ref.watch(shelfLayoutProvider);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.auto_stories_outlined,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
              const SizedBox(width: 16),
              Text(
                AppStrings.shelfLayout,
                style: Theme.of(context).textTheme.bodyLarge,
              ),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: SegmentedButton<ShelfLayout>(
              segments: [
                for (final option in ShelfLayout.values)
                  ButtonSegment(
                    value: option,
                    icon: Icon(option.icon),
                    label: Text(option.label),
                  ),
              ],
              selected: {layout},
              showSelectedIcon: false,
              onSelectionChanged: (selection) => unawaited(
                ref
                    .read(shelfLayoutProvider.notifier)
                    .setLayout(selection.first),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 本の更新から読書記録を自動で付けるか
class _AutoReadingLogTile extends ConsumerWidget {
  const _AutoReadingLogTile();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final enabled = ref.watch(autoReadingLogEnabledProvider);
    return SwitchListTile(
      secondary: const Icon(Icons.event_available_outlined),
      title: const Text(AppStrings.autoReadingLogSetting),
      subtitle: const Text(AppStrings.autoReadingLogDescription),
      value: enabled,
      onChanged: (value) => unawaited(
        ref
            .read(autoReadingLogEnabledProvider.notifier)
            .setEnabled(enabled: value),
      ),
    );
  }
}

/// シリーズをまとめて表示するか
class _GroupSeriesTile extends ConsumerWidget {
  const _GroupSeriesTile();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final enabled = ref.watch(groupSeriesProvider);
    return SwitchListTile(
      secondary: const Icon(Icons.layers_outlined),
      title: const Text(AppStrings.groupSeries),
      subtitle: const Text(AppStrings.groupSeriesDescription),
      value: enabled,
      onChanged: (value) => unawaited(
        ref.read(groupSeriesProvider.notifier).setEnabled(enabled: value),
      ),
    );
  }
}

/// テーマの切り替え（システム / ライト / ダーク）
class _ThemeModeTile extends ConsumerWidget {
  const _ThemeModeTile();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref.watch(themeModeProvider);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.palette_outlined,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
              const SizedBox(width: 16),
              Text(
                AppStrings.theme,
                style: Theme.of(context).textTheme.bodyLarge,
              ),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: SegmentedButton<ThemeMode>(
              segments: const [
                ButtonSegment(
                  value: ThemeMode.system,
                  icon: Icon(Icons.brightness_auto_outlined),
                  label: Text(AppStrings.themeSystem),
                ),
                ButtonSegment(
                  value: ThemeMode.light,
                  icon: Icon(Icons.light_mode_outlined),
                  label: Text(AppStrings.themeLight),
                ),
                ButtonSegment(
                  value: ThemeMode.dark,
                  icon: Icon(Icons.dark_mode_outlined),
                  label: Text(AppStrings.themeDark),
                ),
              ],
              selected: {themeMode},
              showSelectedIcon: false,
              onSelectionChanged: (selection) => unawaited(
                ref
                    .read(themeModeProvider.notifier)
                    .setThemeMode(selection.first),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// セクションの見出し
class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      child: Text(
        title,
        style: Theme.of(context).textTheme.titleSmall
            ?.copyWith(color: Theme.of(context).colorScheme.primary),
      ),
    );
  }
}

/// 外部ページを開くリスト項目
class _LinkTile extends ConsumerWidget {
  const _LinkTile({required this.icon, required this.title, required this.uri});

  final IconData icon;
  final String title;
  final Uri uri;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ListTile(
      leading: Icon(icon),
      title: Text(title),
      trailing: const Icon(Icons.open_in_new),
      onTap: () => _open(context, ref),
    );
  }

  Future<void> _open(BuildContext context, WidgetRef ref) async {
    final messenger = ScaffoldMessenger.of(context);
    final launcher = ref.read(urlLauncherProvider);
    bool opened;
    try {
      opened = await launcher(uri);
    } on Exception catch (e, stackTrace) {
      _log.warning('URLを開けなかった: $uri', e, stackTrace);
      opened = false;
    }
    if (!opened) {
      messenger.showSnackBar(
        SnackBar(content: Text(AppStrings.cannotOpen(title))),
      );
    }
  }
}
