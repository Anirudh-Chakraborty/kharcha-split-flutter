package com.anirudhchakraborty.kharcha

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.widget.RemoteViews
import java.text.DateFormat
import java.util.Date

class BalanceWidget : AppWidgetProvider() {
    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) {
        render(context)
    }

    companion object {
        const val ADD = "com.anirudhchakraborty.kharcha.ADD_BILL"

        fun render(context: Context) {
            val prefs = context.getSharedPreferences("balances", 0)
            val time = prefs.getLong("updated", 0)
            val stale = prefs.getBoolean("stale", false) || System.currentTimeMillis() - time >= 1800000
            val label = if (stale) "Stale" else "Cached"
            val date = DateFormat.getDateTimeInstance(DateFormat.SHORT, DateFormat.SHORT).format(Date(time))
            val views = RemoteViews(context.packageName, R.layout.balance_widget)
            views.setTextViewText(R.id.amounts, prefs.getString("summary", "Open Kharcha to load balances"))
            views.setTextViewText(R.id.freshness, if (time == 0L) "" else "$label · Updated $date")
            for (id in listOf(R.id.new_bill, R.id.open_app)) {
                val intent = Intent(context, MainActivity::class.java).apply {
                    action = if (id == R.id.new_bill) ADD else Intent.ACTION_MAIN
                    flags = Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP
                }
                views.setOnClickPendingIntent(id, PendingIntent.getActivity(context, id, intent,
                    PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT))
            }
            AppWidgetManager.getInstance(context).updateAppWidget(ComponentName(context, BalanceWidget::class.java), views)
        }
    }
}
