import 'package:book_manager/constants/app_strings.dart';
import 'package:book_manager/models/purchase_info.dart';
import 'package:book_manager/providers/books_provider.dart';
import 'package:book_manager/providers/purchase_info_provider.dart';
import 'package:book_manager/screens/purchase_info_form_screen.dart';
import 'package:book_manager/utils/app_logger.dart';
import 'package:book_manager/utils/currency_formatter.dart';
import 'package:book_manager/utils/date_formatter.dart';
import 'package:book_manager/widgets/purchase_info_fields.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';

const _log = AppLogger('PurchaseInfo');

/// 本の詳細画面の「購入情報」セクション
class PurchaseInfoSection extends ConsumerWidget {
  const PurchaseInfoSection({super.key, required this.bookId});

  final String bookId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final purchasesAsync = ref.watch(purchaseInfosProvider(bookId));
    final textTheme = Theme.of(context).textTheme;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  AppStrings.purchaseInfo,
                  style: textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                IconButton(
                  onPressed: () => openPurchaseInfoForm(context, bookId),
                  icon: const Icon(Icons.add),
                  tooltip: AppStrings.addPurchaseInfo,
                ),
              ],
            ),
            const Divider(),
            purchasesAsync.when(
              data: (purchases) {
                if (purchases.isEmpty) {
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Text(
                      AppStrings.noPurchaseInfo,
                      style: textTheme.bodyMedium?.copyWith(
                        color: Theme.of(context).colorScheme.outline,
                      ),
                    ),
                  );
                }
                return Column(
                  children: [
                    for (final purchase in purchases)
                      _PurchaseInfoTile(purchase: purchase),
                  ],
                );
              },
              loading: () => const Padding(
                padding: EdgeInsets.all(8),
                child: Center(child: CircularProgressIndicator()),
              ),
              error: (error, _) => Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    AppStrings.purchaseInfoLoadError,
                    style: textTheme.bodyMedium?.copyWith(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                  TextButton(
                    onPressed: () =>
                        ref.invalidate(purchaseInfosProvider(bookId)),
                    child: const Text(AppStrings.retry),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 購入情報の追加・編集画面を開く
Future<void> openPurchaseInfoForm(
  BuildContext context,
  String bookId, {
  PurchaseInfo? purchase,
}) async {
  await Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (context) =>
          PurchaseInfoFormScreen(bookId: bookId, purchase: purchase),
    ),
  );
}

/// 購入情報1件（タップで編集、メニューから削除）
class _PurchaseInfoTile extends ConsumerWidget {
  const _PurchaseInfoTile({required this.purchase});

  final PurchaseInfo purchase;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textTheme = Theme.of(context).textTheme;
    final details = <(String, String)>[
      if (purchase.purchasedAt != null)
        (AppStrings.purchasedDate, formatDate(purchase.purchasedAt!)),
      if (purchase.platformLabel != null)
        (AppStrings.platform, purchase.platformLabel!),
      if (purchase.subscription.isSubscription)
        (AppStrings.subscription, purchase.subscription.displayName),
      if (purchase.price != null)
        (AppStrings.paidPrice, formatYen(purchase.price!)),
      if (purchase.note != null) (AppStrings.purchaseNote, purchase.note!),
    ];

    return InkWell(
      onTap: () =>
          openPurchaseInfoForm(context, purchase.bookId, purchase: purchase),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 12, right: 12),
              child: Icon(
                purchaseFormatIcon(purchase.format),
                color: Theme.of(context).colorScheme.primary,
              ),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 12, bottom: 4),
                    child: Text(
                      AppStrings.purchaseTitle(
                        purchase.format.displayName,
                        purchase.platformLabel,
                      ),
                      style: textTheme.bodyLarge?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  for (final (label, value) in details)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SizedBox(
                            width: 72,
                            child: Text(
                              label,
                              style: textTheme.bodySmall?.copyWith(
                                color: Theme.of(context)
                                    .colorScheme
                                    .onSurfaceVariant,
                              ),
                            ),
                          ),
                          Expanded(
                            child: Text(value, style: textTheme.bodyMedium),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            PopupMenuButton<String>(
              onSelected: (value) async {
                if (value == 'edit') {
                  await openPurchaseInfoForm(
                    context,
                    purchase.bookId,
                    purchase: purchase,
                  );
                } else if (value == 'delete') {
                  await _confirmDelete(context, ref);
                }
              },
              itemBuilder: (context) => const [
                PopupMenuItem(value: 'edit', child: Text(AppStrings.edit)),
                PopupMenuItem(value: 'delete', child: Text(AppStrings.delete)),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmDelete(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text(AppStrings.deletePurchaseInfo),
        content: const Text(AppStrings.deletePurchaseInfoConfirm),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text(AppStrings.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
            ),
            child: const Text(AppStrings.delete),
          ),
        ],
      ),
    );
    if (confirmed != true) {
      return;
    }

    try {
      await ref
          .read(purchaseInfoRepositoryProvider)
          .deletePurchaseInfo(purchase.id);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text(AppStrings.purchaseInfoDeleted)),
        );
      }
    } catch (e, stackTrace) {
      _log.error('購入情報の削除に失敗', e, stackTrace);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text(AppStrings.purchaseInfoDeleteError)),
        );
      }
    } finally {
      // 本の更新日時が変わるので、本棚の並びも取り直す
      ref
        ..invalidate(purchaseInfosProvider(purchase.bookId))
        ..invalidate(booksProvider);
    }
  }
}
