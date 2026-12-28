import 'package:book_manager/constants/app_strings.dart';
import 'package:book_manager/models/purchase_info.dart';
import 'package:book_manager/widgets/date_picker_field.dart';
import 'package:flutter/services.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:material_ui/material_ui.dart';

/// 購入情報の入力欄（形態に応じて購入先・読み放題の選択肢が変わる）
///
/// 購入情報の追加・編集画面と本の登録画面で使う。親の [Form] の中に置くと、
/// 支払額の入力チェックが親の validate() で行われる。
class PurchaseInfoFields extends HookWidget {
  const PurchaseInfoFields({
    super.key,
    required this.value,
    required this.onChanged,
  });

  final PurchaseInfoDraft value;
  final ValueChanged<PurchaseInfoDraft> onChanged;

  @override
  Widget build(BuildContext context) {
    // テキスト欄は最初の値だけ使い、以降は入力のたびに onChanged で親へ渡す
    final customPlatformController = useTextEditingController(
      text: value.customPlatform ?? '',
    );
    final priceController = useTextEditingController(
      text: value.price?.toString() ?? '',
    );
    final noteController = useTextEditingController(text: value.note ?? '');
    final titleStyle = Theme.of(context).textTheme.titleMedium;
    // 読み放題を選ぶ前の支払額（「なし（購入）」に戻したときに戻す）
    final priceBeforeSubscription = useRef<int?>(null);

    // 読み放題では本ごとの支払いが無いので、選んだら支払額を 0 にする。
    // 選んだあとに手で直した金額は変えない
    void changeWithPrice(PurchaseInfoDraft next) {
      final isSubscription = next.subscription.isSubscription;
      if (isSubscription == value.subscription.isSubscription) {
        onChanged(next);
        return;
      }
      final int? price;
      if (isSubscription) {
        priceBeforeSubscription.value = value.price;
        price = 0;
      } else {
        price = value.price == 0 ? priceBeforeSubscription.value : value.price;
      }
      priceController.text = price?.toString() ?? '';
      onChanged(next.copyWith(price: price));
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 形態
        Text(AppStrings.bookFormat, style: titleStyle),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: BookFormat.values.map((format) {
            return ChoiceChip(
              avatar: Icon(purchaseFormatIcon(format), size: 18),
              label: Text(format.displayName),
              selected: value.format == format,
              onSelected: (selected) {
                if (selected) {
                  changeWithPrice(value.withFormat(format));
                }
              },
            );
          }).toList(),
        ),
        const SizedBox(height: 16),

        // 購入先（もう一度押すと選択を外す）
        Text(AppStrings.platform, style: titleStyle),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: BookPlatform.forFormat(value.format).map((platform) {
            return ChoiceChip(
              label: Text(platform.displayName),
              selected: value.platform == platform,
              onSelected: (selected) {
                onChanged(value.copyWith(platform: selected ? platform : null));
              },
            );
          }).toList(),
        ),
        if (value.platform == BookPlatform.other) ...[
          const SizedBox(height: 12),
          TextFormField(
            controller: customPlatformController,
            decoration: const InputDecoration(
              labelText: AppStrings.customPlatformLabel,
              hintText: AppStrings.customPlatformHint,
              border: OutlineInputBorder(),
            ),
            textInputAction: TextInputAction.next,
            onChanged: (text) =>
                onChanged(value.copyWith(customPlatform: text)),
          ),
        ],
        const SizedBox(height: 16),

        // 読み放題（電子書籍のみ）
        if (value.format == BookFormat.ebook) ...[
          Text(AppStrings.subscription, style: titleStyle),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: SubscriptionService.values.map((service) {
              return ChoiceChip(
                label: Text(service.displayName),
                selected: value.subscription == service,
                onSelected: (selected) {
                  if (selected) {
                    changeWithPrice(value.copyWith(subscription: service));
                  }
                },
              );
            }).toList(),
          ),
          const SizedBox(height: 16),
        ],

        // 購入日
        DatePickerField(
          label: AppStrings.purchasedDate,
          date: value.purchasedAt,
          clearable: true,
          onDateChanged: (date) => onChanged(value.copyWith(purchasedAt: date)),
        ),

        // 支払額
        TextFormField(
          controller: priceController,
          decoration: const InputDecoration(
            labelText: AppStrings.paidPrice,
            hintText: AppStrings.priceHint,
            helperText: AppStrings.paidPriceHelper,
            prefixText: AppStrings.pricePrefix,
            border: OutlineInputBorder(),
          ),
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          validator: (text) {
            if (text == null || text.isEmpty) {
              return null;
            }
            if (int.tryParse(text) == null) {
              return AppStrings.priceTooLarge;
            }
            return null;
          },
          textInputAction: TextInputAction.next,
          onChanged: (text) =>
              onChanged(value.copyWith(price: int.tryParse(text))),
        ),
        const SizedBox(height: 16),

        // 備考
        TextFormField(
          controller: noteController,
          decoration: const InputDecoration(
            labelText: AppStrings.purchaseNote,
            hintText: AppStrings.purchaseNoteHint,
            border: OutlineInputBorder(),
          ),
          maxLines: 2,
          onChanged: (text) => onChanged(value.copyWith(note: text)),
        ),
      ],
    );
  }
}

/// 形態ごとのアイコン
IconData purchaseFormatIcon(BookFormat format) {
  switch (format) {
    case BookFormat.paper:
      return Icons.menu_book;
    case BookFormat.ebook:
      return Icons.tablet_android;
    case BookFormat.audiobook:
      return Icons.headphones;
  }
}
