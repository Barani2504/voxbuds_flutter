package com.voxbuds.app

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetProvider

class VoxHomeWidgetProvider : HomeWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences,
    ) {
        appWidgetIds.forEach { widgetId ->
            val views = RemoteViews(context.packageName, R.layout.vox_home_widget).apply {
                val title = widgetData.getString("vox_track_title", "Midnight Violet") ?: "Midnight Violet"
                val artist = widgetData.getString("vox_track_artist", "Aria Solis") ?: "Aria Solis"
                val playing = widgetData.getBoolean("vox_track_playing", false)
                val pulse = widgetData.getString("vox_live_pulse", "2 rooms live") ?: "2 rooms live"

                setTextViewText(R.id.widget_track_title, title)
                setTextViewText(
                    R.id.widget_track_artist,
                    if (playing) "$artist • Playing now" else "$artist • Paused",
                )
                setTextViewText(R.id.widget_live_pulse, pulse)

                val launchIntent = Intent(context, MainActivity::class.java)
                val pendingIntent = PendingIntent.getActivity(
                    context,
                    0,
                    launchIntent,
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
                )
                setOnClickPendingIntent(R.id.widget_root, pendingIntent)
            }
            appWidgetManager.updateAppWidget(widgetId, views)
        }
    }
}
