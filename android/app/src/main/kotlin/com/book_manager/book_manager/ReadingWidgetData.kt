package com.book_manager.book_manager

import android.content.SharedPreferences
import java.text.SimpleDateFormat
import java.util.Calendar
import java.util.Locale

/**
 * アプリ（Dart の HomeWidgetData）から受け取った、ウィジェットに出す情報
 *
 * キーは lib/utils/home_widget_data.dart の HomeWidgetKeys と合わせる。
 */
data class ReadingWidgetData(
    val bookId: String?,
    val title: String?,
    val author: String?,
    val progressText: String?,
    val progressPercent: Int?,
    val coverPath: String?,
    val streakDays: Int,
    val lastReadDate: String?,
) {
  /** 今日の連続読書の状態 */
  enum class TodayStatus { READ_TODAY, NOT_YET, NO_STREAK }

  /**
   * 今日の日付から、連続読書日数と今日読んだかを決める
   *
   * アプリが最後に情報を作った日から日付が変わっていても正しく出せるよう、最後に読んだ日で判断する。
   * 最後に読んだ日が今日なら「今日も読んだ」、昨日なら続いているが「今日はまだ」、それより前なら途切れた。
   */
  fun streakOn(today: Calendar): Pair<Int, TodayStatus> {
    val last = lastReadDate ?: return 0 to TodayStatus.NO_STREAK
    val format = SimpleDateFormat("yyyy-MM-dd", Locale.US)
    val todayText = format.format(today.time)
    val yesterday = (today.clone() as Calendar).apply { add(Calendar.DAY_OF_MONTH, -1) }
    return when (last) {
      todayText -> streakDays to TodayStatus.READ_TODAY
      format.format(yesterday.time) ->
          if (streakDays > 0) streakDays to TodayStatus.NOT_YET else 0 to TodayStatus.NO_STREAK
      else -> 0 to TodayStatus.NO_STREAK
    }
  }

  companion object {
    fun from(prefs: SharedPreferences): ReadingWidgetData {
      fun text(key: String): String? = prefs.getString(key, null)?.takeIf { it.isNotEmpty() }
      fun number(key: String): Int? =
          when (val value = prefs.all[key]) {
            is Int -> value
            is Long -> value.toInt()
            else -> null
          }
      return ReadingWidgetData(
          bookId = text("book_id"),
          title = text("book_title"),
          author = text("book_author"),
          progressText = text("book_progress_text"),
          progressPercent = number("book_progress_percent")?.takeIf { it >= 0 },
          coverPath = text("book_cover"),
          streakDays = number("streak_days") ?: 0,
          lastReadDate = text("last_read_date"),
      )
    }
  }
}
