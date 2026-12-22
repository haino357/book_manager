import 'package:book_manager/constants/app_strings.dart';
import 'package:book_manager/models/purchase_info.dart';
import 'package:book_manager/providers/books_provider.dart';
import 'package:book_manager/providers/purchase_info_provider.dart';
import 'package:book_manager/utils/app_logger.dart';
import 'package:book_manager/widgets/purchase_info_fields.dart';
import 'package:book_manager/widgets/readable_width.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';

const _log = AppLogger('PurchaseInfo');

/// 購入情報の追加・編集画面
class PurchaseInfoFormScreen extends HookConsumerWidget {
  const PurchaseInfoFormScreen({
    super.key,
    required this.bookId,
    this.purchase,
  });

  final String bookId;

  /// 編集する購入情報（null なら追加）
  final PurchaseInfo? purchase;

  bool get isEditing => purchase != null;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final formKey = useMemoized(() => GlobalKey<FormState>());
    final draft = useState(
      purchase?.toDraft() ?? PurchaseInfoDraft(purchasedAt: _today()),
    );
    final isLoading = useState(false);

    return Scaffold(
      appBar: AppBar(
        title: Text(
          isEditing ? AppStrings.editPurchaseInfo : AppStrings.addPurchaseInfo,
        ),
        centerTitle: true,
      ),
      body: Form(
        key: formKey,
        child: ReadableWidth(
          builder: (context, margin) => ListView(
            padding: margin + const EdgeInsets.all(16),
            children: [
              PurchaseInfoFields(
                value: draft.value,
                onChanged: (value) => draft.value = value,
              ),
              const SizedBox(height: 24),
              FilledButton.icon(
                onPressed: isLoading.value
                    ? null
                    : () =>
                          _save(context, ref, formKey, draft.value, isLoading),
                icon: isLoading.value
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.save),
                label: Text(isEditing ? AppStrings.update : AppStrings.save),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _save(
    BuildContext context,
    WidgetRef ref,
    GlobalKey<FormState> formKey,
    PurchaseInfoDraft draft,
    ValueNotifier<bool> isLoading,
  ) async {
    if (!formKey.currentState!.validate()) {
      return;
    }
    isLoading.value = true;

    try {
      final repository = ref.read(purchaseInfoRepositoryProvider);
      if (isEditing) {
        await repository.updatePurchaseInfo(purchase!, draft);
      } else {
        await repository.addPurchaseInfo(bookId: bookId, draft: draft);
      }
      // 本の更新日時が変わるので、本棚の並びも取り直す
      ref
        ..invalidate(purchaseInfosProvider(bookId))
        ..invalidate(booksProvider);

      if (context.mounted) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              isEditing
                  ? AppStrings.purchaseInfoUpdated
                  : AppStrings.purchaseInfoAdded,
            ),
          ),
        );
      }
    } catch (e, stackTrace) {
      _log.error('購入情報の保存に失敗', e, stackTrace);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text(AppStrings.purchaseInfoSaveError),
            backgroundColor: Theme.of(context).colorScheme.error,
          ),
        );
      }
    } finally {
      isLoading.value = false;
    }
  }
}

DateTime _today() {
  final now = DateTime.now();
  return DateTime(now.year, now.month, now.day);
}
