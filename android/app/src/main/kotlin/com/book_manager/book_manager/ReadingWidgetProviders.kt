package com.book_manager.book_manager

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.graphics.BitmapFactory
import android.net.Uri
import android.view.View
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetProvider
import java.io.File
import java.util.Calendar

/** タップしたときに開く URI（本があればその本の詳細画面、なければ本棚） */
private fun launchUri(data: ReadingWidgetData): Uri? =
    data.bookId?.let { Uri.parse("tsundoku://book/${Uri.encode(it)}") }

private fun todayStatusText(context: Context, status: ReadingWidgetData.TodayStatus): String =
    context.getString(
        when (status) {
          ReadingWidgetData.TodayStatus.READ_TODAY -> R.string.widget_read_today
          ReadingWidgetData.TodayStatus.NOT_YET -> R.string.widget_not_read_today
          ReadingWidgetData.TodayStatus.NO_STREAK -> R.string.widget_no_streak
        })

/** 小（2×2）: 連続読書日数と、今日読んだかどうか */
class ReadingWidgetSmallProvider : HomeWidgetProvider() {
  override fun onUpdate(
      context: Context,
      appWidgetManager: AppWidgetManager,
      appWidgetIds: IntArray,
      widgetData: SharedPreferences,
  ) {
    val data = ReadingWidgetData.from(widgetData)
    val (days, status) = data.streakOn(Calendar.getInstance())
    appWidgetIds.forEach { id ->
      val views =
          RemoteViews(context.packageName, R.layout.widget_small).apply {
            setTextViewText(R.id.streak_days, context.getString(R.string.widget_streak_days, days))
            setTextViewText(R.id.today_status, todayStatusText(context, status))
            setOnClickPendingIntent(
                R.id.widget_root,
                HomeWidgetLaunchIntent.getActivity(context, MainActivity::class.java, launchUri(data)))
          }
      appWidgetManager.updateAppWidget(id, views)
    }
  }
}

/** 中（4×2）: 読書中の本の表紙・書名・進み具合と、連続読書日数 */
class ReadingWidgetMediumProvider : HomeWidgetProvider() {
  override fun onUpdate(
      context: Context,
      appWidgetManager: AppWidgetManager,
      appWidgetIds: IntArray,
      widgetData: SharedPreferences,
  ) {
    val data = ReadingWidgetData.from(widgetData)
    val (days, status) = data.streakOn(Calendar.getInstance())
    val cover = data.coverPath?.let { path -> File(path).takeIf { it.exists() } }?.let {
      BitmapFactory.decodeFile(it.absolutePath)
    }
    appWidgetIds.forEach { id ->
      val views =
          RemoteViews(context.packageName, R.layout.widget_medium).apply {
            setTextViewText(
                R.id.title, data.title ?: context.getString(R.string.widget_no_reading_book))
            setTextViewText(R.id.author, data.author ?: "")
            setViewVisibility(R.id.author, if (data.author != null) View.VISIBLE else View.GONE)

            if (cover != null) {
              setImageViewBitmap(R.id.cover, cover)
              setViewVisibility(R.id.cover, View.VISIBLE)
              setViewVisibility(R.id.cover_title, View.GONE)
            } else {
              // 表紙が無い本は、表紙の場所に書名を出す
              setViewVisibility(R.id.cover, View.GONE)
              setTextViewText(R.id.cover_title, data.title ?: "")
              setViewVisibility(R.id.cover_title, View.VISIBLE)
            }

            val percent = data.progressPercent
            setViewVisibility(R.id.progress_bar, if (percent != null) View.VISIBLE else View.GONE)
            if (percent != null) {
              setProgressBar(R.id.progress_bar, 100, percent, false)
            }
            setTextViewText(R.id.progress_text, data.progressText ?: "")
            setViewVisibility(
                R.id.progress_text, if (data.progressText != null) View.VISIBLE else View.GONE)

            val streak =
                if (days > 0) {
                  context.getString(R.string.widget_streak_days_inline, days) +
                      "・" + todayStatusText(context, status)
                } else {
                  todayStatusText(context, status)
                }
            setTextViewText(R.id.streak, streak)
            setOnClickPendingIntent(
                R.id.widget_root,
                HomeWidgetLaunchIntent.getActivity(context, MainActivity::class.java, launchUri(data)))
          }
      appWidgetManager.updateAppWidget(id, views)
    }
  }
}
