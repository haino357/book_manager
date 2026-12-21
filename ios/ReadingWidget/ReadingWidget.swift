import SwiftUI
import WidgetKit

/// アプリと情報を受け渡す App Group（lib/services/home_widget_service.dart と合わせる）
// dev と prod で違うので、ビルド設定の APP_GROUP_ID を Info.plist から読む
private let appGroupId = Bundle.main.object(forInfoDictionaryKey: "AppGroupId") as? String

// MARK: - 情報

/// アプリ（Dart の HomeWidgetData）から受け取った、ウィジェットに出す情報
///
/// キーは lib/utils/home_widget_data.dart の HomeWidgetKeys と合わせる。
struct ReadingWidgetData {
  var bookId: String?
  var title: String?
  var author: String?
  var progressText: String?
  var progressPercent: Int?
  var coverPath: String?
  var streakDays: Int
  var lastReadDate: String?

  static func load() -> ReadingWidgetData {
    let defaults = UserDefaults(suiteName: appGroupId)
    func text(_ key: String) -> String? {
      guard let value = defaults?.string(forKey: key), !value.isEmpty else { return nil }
      return value
    }
    let percent = defaults?.object(forKey: "book_progress_percent") as? Int
    return ReadingWidgetData(
      bookId: text("book_id"),
      title: text("book_title"),
      author: text("book_author"),
      progressText: text("book_progress_text"),
      progressPercent: (percent ?? -1) >= 0 ? percent : nil,
      coverPath: text("book_cover"),
      streakDays: defaults?.integer(forKey: "streak_days") ?? 0,
      lastReadDate: text("last_read_date")
    )
  }

  /// ウィジェットの一覧に出す見本
  static let sample = ReadingWidgetData(
    bookId: nil,
    title: "こころ",
    author: "夏目漱石",
    progressText: "120 / 320ページ（37%）",
    progressPercent: 37,
    coverPath: nil,
    streakDays: 12,
    lastReadDate: dateText(Date())
  )

  /// その日の連続読書日数と、今日読んだか
  ///
  /// アプリが最後に情報を作った日から日付が変わっていても正しく出せるよう、最後に読んだ日で判断する。
  /// 最後に読んだ日が今日なら「今日も読んだ」、昨日なら続いているが「今日はまだ」、それより前なら途切れた。
  func streak(on date: Date) -> (days: Int, status: TodayStatus) {
    guard let last = lastReadDate else { return (0, .noStreak) }
    let calendar = Calendar.current
    if last == Self.dateText(date) {
      return (streakDays, .readToday)
    }
    if let yesterday = calendar.date(byAdding: .day, value: -1, to: date),
      last == Self.dateText(yesterday), streakDays > 0
    {
      return (streakDays, .notYet)
    }
    return (0, .noStreak)
  }

  /// タップしたときに開く URL（本があればその本の詳細画面。home_widget は homeWidget の付いた URL を受け取る）
  var launchUrl: URL? {
    guard let id = bookId?.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) else {
      return URL(string: "tsundoku://home?homeWidget")
    }
    return URL(string: "tsundoku://book/\(id)?homeWidget")
  }

  static func dateText(_ date: Date) -> String {
    let parts = Calendar.current.dateComponents([.year, .month, .day], from: date)
    return String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
  }
}

/// 今日の連続読書の状態
enum TodayStatus {
  case readToday, notYet, noStreak

  var text: String {
    switch self {
    case .readToday: return "今日も読みました"
    case .notYet: return "今日はまだ読んでいません"
    case .noStreak: return "今日から始めましょう"
    }
  }
}

// MARK: - タイムライン

struct ReadingEntry: TimelineEntry {
  let date: Date
  let data: ReadingWidgetData
}

struct ReadingProvider: TimelineProvider {
  func placeholder(in context: Context) -> ReadingEntry {
    ReadingEntry(date: Date(), data: .sample)
  }

  func getSnapshot(in context: Context, completion: @escaping (ReadingEntry) -> Void) {
    completion(ReadingEntry(date: Date(), data: context.isPreview ? .sample : .load()))
  }

  /// 今の表示に加えて、日付が変わったときの表示も入れておく（「今日読んだか」が変わるため）
  func getTimeline(in context: Context, completion: @escaping (Timeline<ReadingEntry>) -> Void) {
    let data = ReadingWidgetData.load()
    let now = Date()
    let calendar = Calendar.current
    let startOfToday = calendar.startOfDay(for: now)
    var entries = [ReadingEntry(date: now, data: data)]
    for day in 1...2 {
      if let midnight = calendar.date(byAdding: .day, value: day, to: startOfToday) {
        entries.append(ReadingEntry(date: midnight.addingTimeInterval(1), data: data))
      }
    }
    completion(Timeline(entries: entries, policy: .atEnd))
  }
}

// MARK: - 見た目

/// アプリのテーマ（indigo）に合わせた色
private enum WidgetColors {
  static let accent = Color(UIColor { trait in
    trait.userInterfaceStyle == .dark
      ? UIColor(red: 0.73, green: 0.76, blue: 1.0, alpha: 1)
      : UIColor(red: 0.29, green: 0.33, blue: 0.57, alpha: 1)
  })
  static let accentContainer = Color(UIColor { trait in
    trait.userInterfaceStyle == .dark
      ? UIColor(red: 0.20, green: 0.23, blue: 0.46, alpha: 1)
      : UIColor(red: 0.87, green: 0.88, blue: 1.0, alpha: 1)
  })
}

/// 小: 連続読書日数と、今日読んだかどうか
struct ReadingSmallView: View {
  let entry: ReadingEntry

  var body: some View {
    let streak = entry.data.streak(on: entry.date)
    VStack(spacing: 4) {
      Text("連続読書")
        .font(.footnote)
        .foregroundStyle(.secondary)
      Text("\(streak.days)日")
        .font(.system(size: 36, weight: .bold))
        .foregroundStyle(WidgetColors.accent)
        .minimumScaleFactor(0.6)
        .lineLimit(1)
      Text(streak.status.text)
        .font(.caption2)
        .foregroundStyle(.secondary)
        .multilineTextAlignment(.center)
        .lineLimit(2)
    }
    .widgetURL(entry.data.launchUrl)
  }
}

/// 中: 読書中の本の表紙・書名・進み具合と、連続読書日数
struct ReadingMediumView: View {
  let entry: ReadingEntry

  var body: some View {
    let data = entry.data
    let streak = data.streak(on: entry.date)
    HStack(spacing: 12) {
      cover
        .frame(width: 64, height: 92)
        .clipShape(RoundedRectangle(cornerRadius: 6))
      VStack(alignment: .leading, spacing: 4) {
        Text(data.title ?? "読書中の本はありません")
          .font(.subheadline.bold())
          .lineLimit(2)
        if let author = data.author {
          Text(author)
            .font(.caption)
            .foregroundStyle(.secondary)
            .lineLimit(1)
        }
        if let percent = data.progressPercent {
          ProgressBar(percent: percent)
            .padding(.top, 4)
        }
        if let progress = data.progressText {
          Text(progress)
            .font(.caption)
            .foregroundStyle(.secondary)
            .lineLimit(1)
        }
        Text(streak.days > 0 ? "連続 \(streak.days)日・\(streak.status.text)" : streak.status.text)
          .font(.caption.bold())
          .foregroundStyle(WidgetColors.accent)
          .lineLimit(1)
          .minimumScaleFactor(0.8)
          .padding(.top, 4)
      }
      Spacer(minLength: 0)
    }
    .widgetURL(data.launchUrl)
  }

  /// 表紙（無い本は、表紙の場所に書名を出す）
  @ViewBuilder private var cover: some View {
    if let path = entry.data.coverPath, let image = UIImage(contentsOfFile: path) {
      Image(uiImage: image)
        .resizable()
        .scaledToFill()
    } else {
      ZStack {
        WidgetColors.accentContainer
        if let title = entry.data.title {
          Text(title)
            .font(.system(size: 10))
            .multilineTextAlignment(.center)
            .lineLimit(4)
            .padding(4)
        } else {
          Image(systemName: "book.closed")
            .font(.title2)
            .foregroundStyle(WidgetColors.accent)
        }
      }
    }
  }
}

/// 進み具合のバー（Android のウィジェットと同じ見た目にするため、図形で描く）
struct ProgressBar: View {
  let percent: Int

  var body: some View {
    GeometryReader { geometry in
      ZStack(alignment: .leading) {
        Capsule().fill(WidgetColors.accentContainer)
        Capsule()
          .fill(WidgetColors.accent)
          .frame(width: geometry.size.width * CGFloat(min(max(percent, 0), 100)) / 100)
      }
    }
    .frame(height: 6)
  }
}

// MARK: - ウィジェット

struct ReadingWidgetSmall: Widget {
  let kind = "ReadingWidgetSmall"

  var body: some WidgetConfiguration {
    StaticConfiguration(kind: kind, provider: ReadingProvider()) { entry in
      ReadingSmallView(entry: entry)
        .containerBackground(.fill.tertiary, for: .widget)
    }
    .configurationDisplayName("連続読書日数")
    .description("連続読書日数と、今日読んだかどうかを表示します")
    .supportedFamilies([.systemSmall])
  }
}

struct ReadingWidgetMedium: Widget {
  let kind = "ReadingWidgetMedium"

  var body: some WidgetConfiguration {
    StaticConfiguration(kind: kind, provider: ReadingProvider()) { entry in
      ReadingMediumView(entry: entry)
        .containerBackground(.fill.tertiary, for: .widget)
    }
    .configurationDisplayName("読書中の本")
    .description("読書中の本の進み具合と、連続読書日数を表示します")
    .supportedFamilies([.systemMedium])
  }
}

@main
struct ReadingWidgetBundle: WidgetBundle {
  var body: some Widget {
    ReadingWidgetSmall()
    ReadingWidgetMedium()
  }
}
