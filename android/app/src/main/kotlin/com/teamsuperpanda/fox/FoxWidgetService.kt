package com.teamsuperpanda.fox

import android.content.Context
import android.content.Intent
import android.net.Uri
import android.view.View
import android.widget.RemoteViews
import android.widget.RemoteViewsService

/** Supplies the recent-note rows for the collection widget. */
class FoxWidgetService : RemoteViewsService() {
    override fun onGetViewFactory(intent: Intent): RemoteViewsFactory {
        return FoxWidgetViewsFactory(applicationContext)
    }
}

private class FoxWidgetViewsFactory(
    private val context: Context,
) : RemoteViewsService.RemoteViewsFactory {
    private var snapshot: FoxWidgetSnapshot? = null

    override fun onCreate() = Unit

    override fun onDataSetChanged() {
        snapshot = FoxWidgetStore.read(context)
    }

    override fun onDestroy() {
        snapshot = null
    }

    override fun getCount(): Int {
        val current = snapshot ?: return 0
        if (current.redacted) return 0
        return current.notes.size
    }

    override fun getViewAt(position: Int): RemoteViews {
        val views = RemoteViews(context.packageName, R.layout.widget_note_row)
        val current = snapshot
        val note = current?.notes?.getOrNull(position)
        if (current == null || note == null) {
            views.setViewVisibility(R.id.widget_row_root, View.GONE)
            return views
        }
        val title = note.title.ifEmpty {
            current.labels.untitledNote.ifEmpty { note.id }
        }
        views.setTextViewText(R.id.widget_row_title, title)
        views.setTextViewText(R.id.widget_row_preview, note.preview)
        views.setViewVisibility(
            R.id.widget_row_preview,
            if (note.preview.isEmpty()) View.GONE else View.VISIBLE,
        )
        val noteColor = parseHexColor(note.color)
        if (noteColor == null) {
            views.setViewVisibility(R.id.widget_row_color, View.GONE)
        } else {
            views.setViewVisibility(R.id.widget_row_color, View.VISIBLE)
            views.setInt(R.id.widget_row_color, "setBackgroundColor", noteColor)
        }
        val fillIn = Intent().apply {
            data = Uri.parse("fox://note/${Uri.encode(note.id)}")
        }
        views.setOnClickFillInIntent(R.id.widget_row_root, fillIn)
        return views
    }

    override fun getLoadingView(): RemoteViews? = null

    override fun getViewTypeCount(): Int = 1

    override fun getItemId(position: Int): Long {
        val id = snapshot?.notes?.getOrNull(position)?.id
        return id?.hashCode()?.toLong() ?: position.toLong()
    }

    override fun hasStableIds(): Boolean = false
}
