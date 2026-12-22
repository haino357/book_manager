import Flutter
import UIKit

/// アプリの画面を表示する ViewController
///
/// iPadOS 26 からは、アプリを窓にすると左上に窓の操作ボタン（赤・黄・緑）が重なり、
/// 戻るボタンなどが押せなくなる。ボタンの高さの分だけ画面の上の余白（safe area）を広げて、
/// 全ての画面がボタンの下から始まるようにする。
class MainViewController: FlutterViewController {
  override func viewDidLayoutSubviews() {
    super.viewDidLayoutSubviews()
    avoidWindowControls()
  }

  override func viewSafeAreaInsetsDidChange() {
    super.viewSafeAreaInsetsDidChange()
    avoidWindowControls()
  }

  private func avoidWindowControls() {
    guard #available(iOS 26.0, *),
      traitCollection.userInterfaceIdiom == .pad,
      let window = view.window
    else {
      return
    }
    let extra: CGFloat
    if fillsScreen(window) {
      // 窓から全画面に戻しても、ボタンを避けた余白の値は窓のときのまま残るので、使わない
      extra = 0
    } else {
      // 自分の余白を広げた分が混ざらないように、画面ではなく window のほうで測る
      let adapted = window.edgeInsets(for: .safeArea(cornerAdaptation: .vertical))
      extra = max(0, adapted.top - window.safeAreaInsets.top)
    }
    if additionalSafeAreaInsets.top != extra {
      additionalSafeAreaInsets.top = extra
    }
  }

  /// 画面いっぱいに出しているか（回転の途中は、縦と横が入れ替わっていることがある）
  private func fillsScreen(_ window: UIWindow) -> Bool {
    guard let screen = window.windowScene?.screen.bounds.size else {
      return true
    }
    let size = window.bounds.size
    return size == screen || size == CGSize(width: screen.height, height: screen.width)
  }
}
