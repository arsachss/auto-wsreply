package com.autoreply.auto_reply

import android.content.Context
import org.json.JSONArray
import org.json.JSONObject

/** Shared storage used by both the Flutter UI (via MainActivity) and the background service. */
object Store {
    private const val PREFS = "auto_reply"
    private const val KEY_CONFIG = "config"
    private const val KEY_LOG = "log"
    private const val KEY_COOLDOWNS = "cooldowns"
    private const val MAX_LOG = 200

    private fun prefs(c: Context) = c.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    fun getConfig(c: Context): String = prefs(c).getString(KEY_CONFIG, "") ?: ""

    fun saveConfig(c: Context, json: String) {
        prefs(c).edit().putString(KEY_CONFIG, json).apply()
    }

    fun configJson(c: Context): JSONObject? = try {
        val s = getConfig(c)
        if (s.isEmpty()) null else JSONObject(s)
    } catch (e: Exception) {
        null
    }

    fun getLog(c: Context): String = prefs(c).getString(KEY_LOG, "[]") ?: "[]"

    fun clearLog(c: Context) {
        prefs(c).edit().putString(KEY_LOG, "[]").apply()
    }

    /** Newest entries first, capped at MAX_LOG. */
    @Synchronized
    fun addLog(c: Context, entry: JSONObject) {
        val old = try { JSONArray(getLog(c)) } catch (e: Exception) { JSONArray() }
        val out = JSONArray()
        out.put(entry)
        for (i in 0 until minOf(old.length(), MAX_LOG - 1)) out.put(old.get(i))
        prefs(c).edit().putString(KEY_LOG, out.toString()).apply()
    }

    @Synchronized
    fun lastReplyTime(c: Context, key: String): Long {
        val obj = cooldowns(c)
        return obj.optLong(key, 0L)
    }

    @Synchronized
    fun setLastReplyTime(c: Context, key: String, time: Long) {
        val obj = cooldowns(c)
        obj.put(key, time)
        // Drop entries older than 2 days so the map doesn't grow forever.
        val cutoff = time - 2 * 24 * 60 * 60 * 1000L
        val stale = mutableListOf<String>()
        obj.keys().forEach { k -> if (obj.optLong(k, 0L) < cutoff) stale.add(k) }
        stale.forEach { obj.remove(it) }
        prefs(c).edit().putString(KEY_COOLDOWNS, obj.toString()).apply()
    }

    private fun cooldowns(c: Context): JSONObject = try {
        JSONObject(prefs(c).getString(KEY_COOLDOWNS, "{}") ?: "{}")
    } catch (e: Exception) {
        JSONObject()
    }
}
