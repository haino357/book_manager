import 'package:book_manager/providers/package_info_provider.dart';
import 'package:book_manager/providers/url_launcher_provider.dart';
import 'package:book_manager/utils/app_urls.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// 設定画面
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  static const String _appName = '読書管理';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final packageInfoAsync = ref.watch(packageInfoProvider);
    final version = packageInfoAsync.when(
      data: (info) => info.version,
      loading: () => '',
      error: (error, stackTrace) => '取得失敗',
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text('設定'),
        centerTitle: true,
      ),
      body: ListView(
        children: [
          // アプリ情報セクション
          const _SectionHeader(title: 'アプリ情報'),
          const ListTile(
            leading: Icon(Icons.info_outline),
            title: Text('アプリ名'),
            subtitle: Text(_appName),
          ),
          ListTile(
            leading: const Icon(Icons.new_releases_outlined),
            title: const Text('バージョン'),
            subtitle: Text(version),
          ),
          ListTile(
            leading: const Icon(Icons.description_outlined),
            title: const Text('ライセンス'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => showLicensePage(
              context: context,
              applicationName: _appName,
              applicationVersion: version,
            ),
          ),

          // サポートセクション
          const _SectionHeader(title: 'サポート'),
          _LinkTile(
            icon: Icons.privacy_tip_outlined,
            title: 'プライバシーポリシー',
            uri: AppUrls.privacyPolicy,
          ),
          _LinkTile(
            icon: Icons.gavel_outlined,
            title: '利用規約',
            uri: AppUrls.termsOfService,
          ),
          _LinkTile(
            icon: Icons.public,
            title: 'アプリ紹介ページ',
            uri: AppUrls.website,
          ),
          _LinkTile(
            icon: Icons.mail_outline,
            title: 'お問い合わせ',
            uri: AppUrls.contact,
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
        style: Theme.of(context).textTheme.titleSmall?.copyWith(
              color: Theme.of(context).colorScheme.primary,
            ),
      ),
    );
  }
}

/// 外部ページを開くリスト項目
class _LinkTile extends ConsumerWidget {
  const _LinkTile({
    required this.icon,
    required this.title,
    required this.uri,
  });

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
    } on Exception catch (e) {
      debugPrint('URLを開けませんでした: $uri ($e)');
      opened = false;
    }
    if (!opened) {
      messenger.showSnackBar(
        SnackBar(content: Text('$titleを開けませんでした')),
      );
    }
  }
}
