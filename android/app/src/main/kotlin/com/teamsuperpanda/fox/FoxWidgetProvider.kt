package com.teamsuperpanda.fox

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.graphics.Color
import android.net.Uri
import android.os.Bundle
import android.view.View
import android.widget.RemoteViews

/** Home-screen widget: quick capture plus the most recent or pinned notes. */
class FoxWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
    ) {
        appWidgetIds.forEach { updateWidget(context, appWidgetManager, it) }
    }

    override fun onAppWidgetOptionsChanged(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetId: Int,
        newOptions: Bundle,
    ) {
        updateWidget(context, appWidgetManager, appWidgetId)
    }

    companion object {
        private const val QUICK_ADD_REQUEST_CODE = 1001
        private const val ROW_TEMPLATE_REQUEST_CODE = 1002
        private const val NEW_NOTE_LINK = "fox://new"

        fun updateAllWidgets(context: Context) {
            val manager = AppWidgetManager.getInstance(context) ?: return
            val component = ComponentName(context, FoxWidgetProvider::class.java)
            manager.getAppWidgetIds(component).forEach {
                updateWidget(context, manager, it)
            }
        }

        private fun updateWidget(
            context: Context,
            manager: AppWidgetManager,
            widgetId: Int,
        ) {
            val snapshot = FoxWidgetStore.read(context)
            val labels = snapshot?.labels ?: FoxWidgetLabels.EMPTY
            val redacted = snapshot?.redacted == true
            val views = RemoteViews(context.packageName, R.layout.widget_fox)

            views.setTextViewText(R.id.widget_title, labels.recentNotes)
            views.setViewVisibility(
                R.id.widget_title,
                if (labels.recentNotes.isEmpty()) View.GONE else View.VISIBLE,
            )
            views.setTextViewText(R.id.widget_quick_add, "+")
            val quickAddLabel = labels.quickCapture.ifEmpty { labels.newNote }
            if (quickAddLabel.isNotEmpty()) {
                views.setContentDescription(R.id.widget_quick_add, quickAddLabel)
            }
            val accent = snapshot?.accentColor
                ?: parseHexColor(FoxWidgetStore.DEFAULT_ACCENT)
            if (accent != null) {
                views.setInt(R.id.widget_quick_add, "setBackgroundColor", accent)
                val onAccent = if (isLightColor(accent)) Color.BLACK else Color.WHITE
                views.setTextColor(R.id.widget_quick_add, onAccent)
            }
            views.setOnClickPendingIntent(
                R.id.widget_quick_add,
                launchIntent(context, QUICK_ADD_REQUEST_CODE, NEW_NOTE_LINK, mutable = false),
            )

            val emptyText = if (redacted) labels.hiddenTitles else labels.noNotes
            views.setTextViewText(R.id.widget_empty, emptyText)
            views.setEmptyView(R.id.widget_list, R.id.widget_empty)

            val serviceIntent = Intent(context, FoxWidgetService::class.java).apply {
                data = Uri.parse("fox://widget/$widgetId")
            }
            views.setRemoteAdapter(R.id.widget_list, serviceIntent)
            // Fill-in intents add each note's link, so the template must stay
            // mutable for the launcher to merge them in.
            views.setPendingIntentTemplate(
                R.id.widget_list,
                launchIntent(context, ROW_TEMPLATE_REQUEST_CODE, null, mutable = true),
            )

            manager.updateAppWidget(widgetId, views)
            manager.notifyAppWidgetViewDataChanged(widgetId, R.id.widget_list)
        }

        private fun launchIntent(
            context: Context,
            requestCode: Int,
            link: String?,
            mutable: Boolean,
        ): PendingIntent {
            val intent = Intent(context, MainActivity::class.java).apply {
                action = Intent.ACTION_VIEW
                if (link != null) data = Uri.parse(link)
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP
            }
            val mutability = if (mutable) {
                PendingIntent.FLAG_MUTABLE
            } else {
                PendingIntent.FLAG_IMMUTABLE
            }
            return PendingIntent.getActivity(
                context.applicationContext,
                requestCode,
                intent,
                PendingIntent.FLAG_UPDATE_CURRENT or mutability,
            )
        }

        private fun isLightColor(color: Int): Boolean {
            val luminance = (
                0.299 * Color.red(color) +
                    0.587 * Color.green(color) +
                    0.114 * Color.blue(color)
                ) / 255.0
            return luminance > 0.6
        }
    }
}
