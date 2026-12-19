package com.teamsuperpanda.fox

import android.content.Context
import android.graphics.Color
import org.json.JSONArray
import org.json.JSONException
import org.json.JSONObject

/** Strings the Dart side localizes into the snapshot. */
data class FoxWidgetLabels(
    val quickCapture: String,
    val newNote: String,
    val recentNotes: String,
    val noNotes: String,
    val untitledNote: String,
    val hiddenTitles: String,
) {
    companion object {
        val EMPTY = FoxWidgetLabels("", "", "", "", "", "")
    }
}

data class FoxWidgetNote(
    val id: String,
    val title: String,
    val preview: String,
    val pinned: Boolean,
    val color: String?,
)

data class FoxWidgetSnapshot(
    val version: Int,
    val accent: String,
    val redacted: Boolean,
    val labels: FoxWidgetLabels,
    val notes: List<FoxWidgetNote>,
) {
    val accentColor: Int?
        get() = parseHexColor(accent)
}

internal fun parseHexColor(hex: String?): Int? {
    if (hex == null || hex.length != 7 || !hex.startsWith("#")) return null
    return try {
        Color.parseColor(hex)
    } catch (_: IllegalArgumentException) {
        null
    }
}

/**
 * Private widget storage. The app writes one small JSON snapshot here over the
 * `fox/home_widgets` method channel; widgets only ever read it. The widget never
 * touches Hive.
 */
object FoxWidgetStore {
    const val CHANNEL = "fox/home_widgets"
    const val DEFAULT_ACCENT = "#8B9A6B"
    private const val SNAPSHOT_VERSION = 1
    private const val PREFS_NAME = "fox_widgets"
    private const val KEY_SNAPSHOT = "snapshot"

    fun save(context: Context, snapshotJson: String) {
        context.applicationContext
            .getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            .edit()
            .putString(KEY_SNAPSHOT, snapshotJson)
            .apply()
    }

    fun read(context: Context): FoxWidgetSnapshot? {
        val raw = context.applicationContext
            .getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            .getString(KEY_SNAPSHOT, null) ?: return null
        return decode(raw)
    }

    fun decode(raw: String): FoxWidgetSnapshot? {
        return try {
            val root = JSONObject(raw)
            if (root.optInt("version", 0) != SNAPSHOT_VERSION) return null
            val labelsJson = root.optJSONObject("labels") ?: JSONObject()
            val labels = FoxWidgetLabels(
                quickCapture = labelsJson.optString("quickCapture"),
                newNote = labelsJson.optString("newNote"),
                recentNotes = labelsJson.optString("recentNotes"),
                noNotes = labelsJson.optString("noNotes"),
                untitledNote = labelsJson.optString("untitledNote"),
                hiddenTitles = labelsJson.optString("hiddenTitles"),
            )
            val notesJson: JSONArray = root.optJSONArray("notes") ?: JSONArray()
            val notes = ArrayList<FoxWidgetNote>(notesJson.length())
            for (index in 0 until notesJson.length()) {
                val item = notesJson.optJSONObject(index) ?: continue
                val id = item.optString("id")
                if (id.isEmpty()) continue
                val color = if (item.has("color") && !item.isNull("color")) {
                    item.optString("color")
                } else {
                    null
                }
                notes.add(
                    FoxWidgetNote(
                        id = id,
                        title = item.optString("title"),
                        preview = item.optString("preview"),
                        pinned = item.optBoolean("pinned", false),
                        color = color,
                    )
                )
            }
            FoxWidgetSnapshot(
                version = SNAPSHOT_VERSION,
                accent = root.optString("accent", DEFAULT_ACCENT)
                    .ifEmpty { DEFAULT_ACCENT },
                redacted = root.optBoolean("redacted", false),
                labels = labels,
                notes = notes,
            )
        } catch (_: JSONException) {
            null
        }
    }
}
