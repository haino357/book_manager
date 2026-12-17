import 'package:book_manager/constants/app_strings.dart';
import 'package:flutter/services.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:material_ui/material_ui.dart';

/// 1項目だけを編集するダイアログを開く
///
/// 保存したら入力した文字列（前後の空白を除く。空なら空文字）を、
/// キャンセルしたら null を返す。
Future<String?> showTextEditDialog(
  BuildContext context, {
  required String title,
  required String label,
  String initialValue = '',
  String? hintText,
  String? prefixText,
  TextInputType? keyboardType,
  List<TextInputFormatter>? inputFormatters,
  FormFieldValidator<String>? validator,
}) {
  return showDialog<String>(
    context: context,
    builder: (context) => _TextEditDialog(
      title: title,
      label: label,
      initialValue: initialValue,
      hintText: hintText,
      prefixText: prefixText,
      keyboardType: keyboardType,
      inputFormatters: inputFormatters,
      validator: validator,
    ),
  );
}

class _TextEditDialog extends HookWidget {
  const _TextEditDialog({
    required this.title,
    required this.label,
    required this.initialValue,
    this.hintText,
    this.prefixText,
    this.keyboardType,
    this.inputFormatters,
    this.validator,
  });

  final String title;
  final String label;
  final String initialValue;
  final String? hintText;
  final String? prefixText;
  final TextInputType? keyboardType;
  final List<TextInputFormatter>? inputFormatters;
  final FormFieldValidator<String>? validator;

  @override
  Widget build(BuildContext context) {
    final formKey = useMemoized(() => GlobalKey<FormState>());
    final controller = useTextEditingController(text: initialValue);

    void submit() {
      if (formKey.currentState!.validate()) {
        Navigator.of(context).pop(controller.text.trim());
      }
    }

    return AlertDialog(
      title: Text(title),
      content: Form(
        key: formKey,
        child: TextFormField(
          controller: controller,
          autofocus: true,
          decoration: InputDecoration(
            labelText: label,
            hintText: hintText,
            prefixText: prefixText,
            border: const OutlineInputBorder(),
          ),
          keyboardType: keyboardType,
          inputFormatters: inputFormatters,
          validator: validator,
          onFieldSubmitted: (_) => submit(),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text(AppStrings.cancel),
        ),
        FilledButton(onPressed: submit, child: const Text(AppStrings.save)),
      ],
    );
  }
}
