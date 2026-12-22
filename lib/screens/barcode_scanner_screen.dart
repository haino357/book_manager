import 'dart:async';
import 'dart:io';

import 'package:book_manager/constants/app_strings.dart';
import 'package:book_manager/providers/url_launcher_provider.dart';
import 'package:book_manager/utils/app_logger.dart';
import 'package:book_manager/utils/breakpoints.dart';
import 'package:book_manager/utils/isbn_barcode.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

const _log = AppLogger('BarcodeScanner');

/// バーコードの読み取り画面を開き、読み取った ISBN を返す関数の型（閉じたら null）
typedef BarcodeScannerLauncher = Future<String?> Function(BuildContext context);

/// バーコードの読み取り画面を開く関数
///
/// テストではカメラを使えないため、override して ISBN を返す関数に差し替える。
final barcodeScannerLauncherProvider = Provider<BarcodeScannerLauncher>((ref) {
  return (context) => Navigator.of(context).push<String>(
    MaterialPageRoute(builder: (context) => const BarcodeScannerScreen()),
  );
});

/// 本の ISBN バーコードをカメラで読み取る画面
///
/// ISBN（978 / 979 から始まる13桁）を読み取ったら、その ISBN を返して閉じる。
class BarcodeScannerScreen extends HookConsumerWidget {
  const BarcodeScannerScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final controller = useMemoized(
      () => MobileScannerController(
        // ISBN のバーコードは EAN-13（ほかの形式は読まずに速くする）
        formats: const [BarcodeFormat.ean13],
        detectionSpeed: DetectionSpeed.noDuplicates,
      ),
    );
    useEffect(
      () =>
          () => unawaited(controller.dispose()),
      [controller],
    );
    // 下の段のバーコードなど、ISBN ではないものを読んだときの案内
    final showNotIsbnHint = useState(false);
    final done = useRef(false);

    void onDetect(BarcodeCapture capture) {
      if (done.value) {
        return;
      }
      final result = scanResultFromBarcodes(
        capture.barcodes.map((barcode) => barcode.rawValue),
      );
      switch (result) {
        case IsbnScanned(:final isbn):
          done.value = true;
          _log.info('ISBN を読み取った');
          Navigator.of(context).pop(isbn);
        case NotIsbnScanned():
          showNotIsbnHint.value = true;
        case null:
          break;
      }
    }

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        title: const Text(AppStrings.scanBarcode),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.flashlight_on_outlined),
            tooltip: AppStrings.toggleTorch,
            onPressed: () => unawaited(controller.toggleTorch()),
          ),
        ],
      ),
      body: Stack(
        fit: StackFit.expand,
        children: [
          MobileScanner(
            controller: controller,
            onDetect: onDetect,
            errorBuilder: (context, error) => _ScannerError(error: error),
          ),
          // 読み取る位置の枠（カメラの映像の上なので、テーマに関係なく白）
          IgnorePointer(
            child: Center(
              child: Container(
                width: 280,
                height: 140,
                decoration: BoxDecoration(
                  border: Border.all(color: Colors.white, width: 3),
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ),
          Positioned(
            left: 24,
            right: 24,
            bottom: 48,
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: Breakpoints.readableWidth,
                ),
                child: _ScanHint(
                  text: showNotIsbnHint.value
                      ? AppStrings.scanNotIsbnHint
                      : AppStrings.scanBarcodeHint,
                  emphasized: showNotIsbnHint.value,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 画面の下に出す案内（カメラの映像の上なので、テーマに関係なく黒地に白）
class _ScanHint extends StatelessWidget {
  const _ScanHint({required this.text, required this.emphasized});

  final String text;
  final bool emphasized;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(12),
        border: emphasized ? Border.all(color: Colors.amber, width: 2) : null,
      ),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: const TextStyle(color: Colors.white, fontSize: 14),
      ),
    );
  }
}

/// カメラを使えないときの表示（許可されていない・使えない端末など）
class _ScannerError extends ConsumerWidget {
  const _ScannerError({required this.error});

  final MobileScannerException error;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isPermissionDenied =
        error.errorCode == MobileScannerErrorCode.permissionDenied;
    if (!isPermissionDenied) {
      _log.warning('カメラを使えない（${error.errorCode.name}）', error);
    }
    return ColoredBox(
      color: Colors.black,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.no_photography_outlined,
                size: 64,
                color: Colors.white70,
              ),
              const SizedBox(height: 16),
              Text(
                isPermissionDenied
                    ? AppStrings.cameraPermissionDenied
                    : AppStrings.cameraUnavailable,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white, fontSize: 16),
              ),
              // iOS は設定アプリのこのアプリの画面を開ける（Android は開けないので案内だけ）
              if (isPermissionDenied && Platform.isIOS) ...[
                const SizedBox(height: 24),
                FilledButton.icon(
                  icon: const Icon(Icons.settings_outlined),
                  label: const Text(AppStrings.openSettingsApp),
                  onPressed: () => unawaited(
                    ref.read(urlLauncherProvider)(Uri.parse('app-settings:')),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
