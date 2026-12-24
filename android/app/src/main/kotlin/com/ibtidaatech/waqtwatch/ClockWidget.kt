package com.ibtidaatech.waqtwatch

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.view.View
import android.widget.RemoteViews
import java.util.Calendar

/** Live clock and date, with the days left to the next saved event. */
class ClockWidget : AppWidgetProvider() {
    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) {
        for (id in ids) manager.updateAppWidget(id, views(context))
    }

    companion object {
        fun refresh(context: Context) {
            val manager = AppWidgetManager.getInstance(context) ?: return
            val ids = manager.getAppWidgetIds(ComponentName(context, ClockWidget::class.java))
            for (id in ids) manager.updateAppWidget(id, views(context))
        }

        private fun views(context: Context): RemoteViews {
            val v = RemoteViews(context.packageName, R.layout.clock_widget)
            val line = nextEvent(context)
            v.setTextViewText(R.id.widget_event, line)
            v.setViewVisibility(R.id.widget_event, if (line.isEmpty()) View.GONE else View.VISIBLE)
            val open = PendingIntent.getActivity(
                context,
                0,
                Intent(context, MainActivity::class.java),
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )
            v.setOnClickPendingIntent(R.id.widget_root, open)
            return v
        }

        private fun nextEvent(context: Context): String {
            val saved = context.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
            val name = saved.getString("flutter.widget.name", "") ?: ""
            val at = saved.getString("flutter.widget.at", "")?.toLongOrNull()
            if (name.isEmpty() || at == null) return ""
            val days = Math.round((midnight(at) - midnight(System.currentTimeMillis())) / 86400000.0)
            return when {
                days < 0L -> ""
                days == 0L -> "$name: today"
                days == 1L -> "$name: tomorrow"
                else -> "$name: $days days"
            }
        }

        private fun midnight(time: Long): Long = Calendar.getInstance().run {
            timeInMillis = time
            set(Calendar.HOUR_OF_DAY, 0)
            set(Calendar.MINUTE, 0)
            set(Calendar.SECOND, 0)
            set(Calendar.MILLISECOND, 0)
            timeInMillis
        }
    }
}
