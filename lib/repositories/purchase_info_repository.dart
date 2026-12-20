import 'package:book_manager/database/database_helper.dart';
import 'package:book_manager/models/purchase_info.dart';

/// 購入情報のリポジトリ（データアクセス層）
class PurchaseInfoRepository {
  PurchaseInfoRepository({DatabaseHelper? dbHelper})
    : _dbHelper = dbHelper ?? DatabaseHelper();

  final DatabaseHelper _dbHelper;

  /// 購入情報を追加
  Future<PurchaseInfo> addPurchaseInfo({
    required String bookId,
    required PurchaseInfoDraft draft,
  }) async {
    final purchase = PurchaseInfo.fromDraft(bookId: bookId, draft: draft);
    final map = purchase.toMap()..remove('id'); // AUTOINCREMENTのため除外
    final id = await _dbHelper.insertPurchaseInfo(map);
    await _dbHelper.touchBook(bookId, DateTime.now());
    return purchase.copyWith(id: id);
  }

  /// 全ての購入情報を、本の ID ごとにまとめて取得
  Future<Map<String, List<PurchaseInfo>>> getAllPurchaseInfosByBook() async {
    final result = <String, List<PurchaseInfo>>{};
    for (final map in await _dbHelper.queryAllPurchaseInfos()) {
      final purchase = PurchaseInfo.fromMap(map);
      (result[purchase.bookId] ??= []).add(purchase);
    }
    return result;
  }

  /// 本IDで購入情報を取得
  Future<List<PurchaseInfo>> getPurchaseInfosByBookId(String bookId) async {
    final maps = await _dbHelper.queryPurchaseInfosByBookId(bookId);
    return maps.map(PurchaseInfo.fromMap).toList();
  }

  /// 購入情報を入力内容で更新
  Future<PurchaseInfo> updatePurchaseInfo(
    PurchaseInfo purchase,
    PurchaseInfoDraft draft,
  ) async {
    final updated = PurchaseInfo.fromDraft(
      id: purchase.id,
      bookId: purchase.bookId,
      draft: draft,
    );
    await _dbHelper.updatePurchaseInfo(updated.toMap());
    await _dbHelper.touchBook(purchase.bookId, DateTime.now());
    return updated;
  }

  /// 購入情報を削除
  Future<void> deletePurchaseInfo(int id) async {
    final bookId = await _dbHelper.queryBookIdOfPurchaseInfo(id);
    await _dbHelper.deletePurchaseInfo(id);
    if (bookId != null) {
      await _dbHelper.touchBook(bookId, DateTime.now());
    }
  }
}
