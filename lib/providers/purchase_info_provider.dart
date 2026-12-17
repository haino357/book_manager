import 'package:book_manager/models/purchase_info.dart';
import 'package:book_manager/repositories/purchase_info_repository.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

/// 購入情報リポジトリのプロバイダー
final purchaseInfoRepositoryProvider = Provider<PurchaseInfoRepository>((ref) {
  return PurchaseInfoRepository();
});

/// 特定の本の購入情報一覧を取得するプロバイダー
final purchaseInfosProvider = FutureProvider.family<List<PurchaseInfo>, String>(
  (ref, bookId) async {
    final repository = ref.read(purchaseInfoRepositoryProvider);
    return await repository.getPurchaseInfosByBookId(bookId);
  },
);
