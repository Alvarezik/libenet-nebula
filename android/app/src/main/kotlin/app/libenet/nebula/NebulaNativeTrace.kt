package app.libenet.nebula

import android.content.Context
import org.json.JSONArray

/**
 * Opt-in diagnostic breadcrumbs for events that can arrive before Dart starts.
 * No phone number, sender, message text, IDs, tokens or packet payloads are
 * stored. This is a local bounded ring, NOT telemetry.
 */
object NebulaNativeTrace {
    private const val STORE = "libenet_developer_trace"
    private const val KEY_ENABLED = "enabled"
    private const val KEY_EVENTS = "events"
    private const val LIMIT = 120
    private const val MAX_AGE_MS = 24L * 60L * 60L * 1000L

    fun enabled(ctx: Context): Boolean = ctx.getSharedPreferences(
        STORE, Context.MODE_PRIVATE
    ).getBoolean(KEY_ENABLED, false)

    @Synchronized
    fun setEnabled(ctx: Context, active: Boolean) {
        val prefs = ctx.getSharedPreferences(STORE, Context.MODE_PRIVATE)
        prefs.edit().putBoolean(KEY_ENABLED, active).apply()
        if (!active) prefs.edit().remove(KEY_EVENTS).apply()
    }

    @Synchronized
    fun record(ctx: Context, event: String) {
        if (!enabled(ctx)) return
        // Whitelist-only events: never put arbitrary FCM data into this store.
        val allowed = setOf(
            "fcm_received", "fcm_empty", "fcm_ignored_by_fkm",
            "fkm_started", "fkm_stopped", "fkm_disabled",
            "process_terminate_requested"
        )
        if (event !in allowed) return
        val prefs = ctx.getSharedPreferences(STORE, Context.MODE_PRIVATE)
        val now = System.currentTimeMillis()
        val result = JSONArray()
        try {
            val previous = JSONArray(prefs.getString(KEY_EVENTS, "[]") ?: "[]")
            for (i in 0 until previous.length()) {
                val row = previous.optJSONArray(i) ?: continue
                if (now - row.optLong(0) in 0..MAX_AGE_MS) {
                    result.put(row)
                }
            }
        } catch (_: Exception) {
            // Corrupt old state is dropped, never used as a request payload.
        }
        result.put(JSONArray().put(now).put(event))
        val clipped = JSONArray()
        for (i in maxOf(0, result.length() - LIMIT) until result.length()) {
            clipped.put(result.getJSONArray(i))
        }
        prefs.edit().putString(KEY_EVENTS, clipped.toString()).apply()
    }

    @Synchronized
    fun read(ctx: Context): List<String> {
        val prefs = ctx.getSharedPreferences(STORE, Context.MODE_PRIVATE)
        val result = mutableListOf<String>()
        val rows = try {
            JSONArray(prefs.getString(KEY_EVENTS, "[]") ?: "[]")
        } catch (_: Exception) { JSONArray() }
        for (i in 0 until rows.length()) {
            val row = rows.optJSONArray(i) ?: continue
            val timestamp = row.optLong(0)
            val event = row.optString(1)
            if (System.currentTimeMillis() - timestamp in 0..MAX_AGE_MS) {
                result.add("$timestamp:$event")
            }
        }
        return result
    }

    @Synchronized
    fun clear(ctx: Context) {
        ctx.getSharedPreferences(STORE, Context.MODE_PRIVATE)
            .edit().remove(KEY_EVENTS).apply()
    }
}
