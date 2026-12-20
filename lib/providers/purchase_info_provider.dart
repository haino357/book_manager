import 'package:book_manager/models/purchase_info.dart';
import 'package:book_manager/providers/books_provider.dart';
import 'package:book_manager/repositories/purchase_info_repository.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

/// 購入情報リポジトリのプロバイダー
final purchaseInfoRepositoryProvider = Provider<PurchaseInfoRepository>((ref) {
  return PurchaseInfoRepository();
});

/// 全ての購入情報（本の ID ごと）
///
/// 購入情報を変えると本の一覧（booksProvider）も取り直すので、それを監視して取り直す。
final allPurchaseInfosProvider =
    FutureProvider<Map<String, List<PurchaseInfo>>>((ref) async {
      await ref.watch(booksProvider.future);
      return await ref
          .read(purchaseInfoRepositoryProvider)
          .getAllPurchaseInfosByBook();
    });

/// 特定の本の購入情報一覧を取得するプロバイダー
final purchaseInfosProvider = FutureProvider.family<List<PurchaseInfo>, String>(
  (ref, bookId) async {
    final repository = ref.read(purchaseInfoRepositoryProvider);
    return await repository.getPurchaseInfosByBookId(bookId);
  },
);
