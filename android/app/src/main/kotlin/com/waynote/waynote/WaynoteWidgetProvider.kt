package com.waynote.waynote

import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.widget.RemoteViews

class WaynoteWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(context: Context, appWidgetManager: AppWidgetManager, appWidgetIds: IntArray) {
        val prefs = context.getSharedPreferences(WaynoteLocationBridge.PREFS, Context.MODE_PRIVATE)
        val area = prefs.getString("areaName", "Waynote") ?: "Waynote"
        val subtitle = prefs.getString("subtitle", "Quiet local guide") ?: "Quiet local guide"
        val offline = prefs.getBoolean("offline", false)

        for (id in appWidgetIds) {
            val views = RemoteViews(context.packageName, R.layout.waynote_widget)
            views.setTextViewText(R.id.widget_badge, if (offline) "Waynote · Offline" else "Waynote")
            views.setTextViewText(R.id.widget_area, area)
            views.setTextViewText(R.id.widget_subtitle, subtitle)
            appWidgetManager.updateAppWidget(id, views)
        }
    }

    companion object {
        fun refreshAll(context: Context) {
            val mgr = AppWidgetManager.getInstance(context)
            val ids = mgr.getAppWidgetIds(ComponentName(context, WaynoteWidgetProvider::class.java))
            if (ids.isNotEmpty()) {
                WaynoteWidgetProvider().onUpdate(context, mgr, ids)
            }
        }
    }
}
