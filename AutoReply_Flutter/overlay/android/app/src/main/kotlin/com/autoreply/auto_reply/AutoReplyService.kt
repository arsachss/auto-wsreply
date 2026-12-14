package com.autoreply.auto_reply

import android.app.Notification
import android.app.PendingIntent
import android.app.RemoteInput
import android.content.Intent
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.service.notification.NotificationListenerService
import android.service.notification.StatusBarNotification
import android.util.Log
import org.json.JSONArray
import org.json.JSONObject

/**
 * Listens to notifications from messaging apps and answers them through the
 * notification's own "Reply" action (the same mechanism WhatAuto uses).
 */
class AutoReplyService : NotificationListenerService() {

    companion object {
        private const val TAG = "AutoReplyService"
        private const val DEDUPE_WINDOW_MS = 2 * 60 * 1000L
    }

    private val handler = Handler(Looper.getMainLooper())

    // Messages already handled recently (apps often re-post the same notification).
    private val recent = HashMap<String, Long>()

    // Last reply we sent per conversation, so we ignore our own message echoed back.
    private val sentReplies = HashMap<String, String>()

    override fun onNotificationPosted(sbn: StatusBarNotification) {
        try {
            handle(sbn)
        } catch (e: Exception) {
            Log.e(TAG, "Failed to handle notification", e)
        }
    }

    private fun handle(sbn: StatusBarNotification) {
        val cfg = Store.configJson(this) ?: return
        if (!cfg.optBoolean("enabled", false)) return

        val pkg = sbn.packageName
        if (!jsonArrayContains(cfg.optJSONArray("apps"), pkg)) return

        val n = sbn.notification ?: return
        if ((n.flags and Notification.FLAG_GROUP_SUMMARY) != 0) return
        if (sbn.isOngoing) return

        val action = findReplyAction(n) ?: return
        val extras = n.extras ?: return

        val sender = extras.getCharSequence(Notification.EXTRA_TITLE)?.toString()?.trim().orEmpty()
        val message = lastMessage(extras)?.trim().orEmpty()
        if (sender.isEmpty() || message.isEmpty()) return

        val isGroup = extras.getBoolean("android.isGroupConversation", false)
        if (isGroup && !cfg.optBoolean("replyToGroups", false)) return

        val convKey = "$pkg|$sender"
        val now = System.currentTimeMillis()

        // Ignore our own reply if the app shows it back in the notification.
        if (sentReplies[convKey] == message) return

        // De-duplicate re-posted notifications.
        val sig = "$convKey|$message"
        synchronized(recent) {
            recent.entries.removeAll { now - it.value > DEDUPE_WINDOW_MS }
            if (recent.containsKey(sig)) return
            recent[sig] = now
        }

        val cooldownMs = cfg.optInt("cooldownMinutes", 0) * 60_000L
        if (cooldownMs > 0 && now - Store.lastReplyTime(this, convKey) < cooldownMs) return

        val senderIds = senderIdentifiers(extras, sender)
        val (reply, ruleName) = pickReply(cfg, message, senderIds) ?: return
        val text = reply.replace("{name}", sender)

        // Reserve the cooldown slot now so a burst of messages only triggers one reply.
        Store.setLastReplyTime(this, convKey, now)

        val delayMs = cfg.optInt("delaySeconds", 0) * 1000L
        handler.postDelayed({
            send(action, text, pkg, sender, message, ruleName, convKey)
        }, delayMs)
    }

    /** Returns (reply, ruleName) or null if nothing should be sent. */
    private fun pickReply(cfg: JSONObject, message: String, senderIds: List<String>): Pair<String, String>? {
        val rules = cfg.optJSONArray("rules") ?: JSONArray()
        val msg = message.trim()
        for (i in 0 until rules.length()) {
            val r = rules.optJSONObject(i) ?: continue
            if (!r.optBoolean("enabled", true)) continue
            val reply = r.optString("reply", "").trim()
            if (reply.isEmpty()) continue

            // Contact filter: everyone / only these / everyone except these.
            val mode = r.optString("contactMode", "any")
            if (mode == "only" || mode == "except") {
                val list = r.optJSONArray("contacts") ?: JSONArray()
                val entries = (0 until list.length()).map { list.optString(it, "").trim() }.filter { it.isNotEmpty() }
                val isListed = entries.any { contactMatches(it, senderIds) }
                if (mode == "only" && !isListed) continue
                if (mode == "except" && isListed) continue
            }

            val keywords = r.optJSONArray("keywords") ?: JSONArray()
            val kws = (0 until keywords.length())
                .map { keywords.optString(it, "").trim() }
                .filter { it.isNotEmpty() }
            val matched = when (r.optString("matchType", "contains")) {
                "all" -> true
                "exact" -> kws.any { msg.equals(it, ignoreCase = true) }
                "starts" -> kws.any { msg.startsWith(it, ignoreCase = true) }
                else -> kws.any { msg.contains(it, ignoreCase = true) }
            }
            if (matched) {
                val name = if (kws.isEmpty()) "Every message" else kws.joinToString(", ")
                return Pair(reply, "Rule: $name")
            }
        }
        if (cfg.optBoolean("defaultReplyEnabled", false)) {
            val def = cfg.optString("defaultReply", "").trim()
            if (def.isNotEmpty()) return Pair(def, "Default reply")
        }
        return null
    }

    private fun send(
        action: Notification.Action,
        text: String,
        pkg: String,
        sender: String,
        message: String,
        ruleName: String,
        convKey: String,
    ) {
        val inputs = action.remoteInputs ?: return
        val intent = Intent()
        val results = Bundle()
        for (ri in inputs) results.putCharSequence(ri.resultKey, text)
        RemoteInput.addResultsToIntent(inputs, intent, results)

        var status = "sent"
        try {
            action.actionIntent.send(this, 0, intent)
            sentReplies[convKey] = text
        } catch (e: PendingIntent.CanceledException) {
            status = "failed"
            Log.w(TAG, "Reply intent was cancelled", e)
        }

        val entry = JSONObject()
            .put("time", System.currentTimeMillis())
            .put("app", pkg)
            .put("sender", sender)
            .put("message", message)
            .put("reply", text)
            .put("rule", ruleName)
            .put("status", status)
        Store.addLog(this, entry)
    }

    /**
     * Everything that might identify the sender: the notification title (contact name,
     * or the phone number for unsaved contacts) plus any names / tel: links / keys the
     * app attaches to the notification.
     */
    private fun senderIdentifiers(extras: Bundle, title: String): List<String> {
        val ids = mutableListOf(title)
        if (Build.VERSION.SDK_INT >= 28) {
            @Suppress("DEPRECATION")
            val people = extras.getParcelableArrayList<android.app.Person>("android.people.list")
            people?.forEach { p ->
                p.name?.toString()?.let { ids.add(it) }
                p.uri?.let { ids.add(it) }
                p.key?.let { ids.add(it) }
            }
            @Suppress("DEPRECATION")
            val msgs = extras.getParcelableArray("android.messages")
            val last = msgs?.lastOrNull() as? Bundle
            @Suppress("DEPRECATION")
            val sp = last?.getParcelable<android.app.Person>("sender_person")
            sp?.name?.toString()?.let { ids.add(it) }
            sp?.uri?.let { ids.add(it) }
            sp?.key?.let { ids.add(it) }
        }
        extras.getStringArray("android.people")?.let { ids.addAll(it) }
        return ids.filter { it.isNotBlank() }
    }

    /** A rule entry is a phone number (7+ digits) or a contact name. */
    private fun contactMatches(entry: String, ids: List<String>): Boolean {
        val entryDigits = entry.filter { it.isDigit() }
        if (entryDigits.length >= 7) {
            // Compare the last 9 digits so 012-345 6789, +60 12-345 6789 and 60123456789 all match.
            val want = entryDigits.takeLast(9)
            return ids.any { id ->
                val d = id.filter { it.isDigit() }
                d.length >= 7 && d.takeLast(9) == want
            }
        }
        return ids.any { it.trim().equals(entry, ignoreCase = true) }
    }

    private fun findReplyAction(n: Notification): Notification.Action? {
        val all = mutableListOf<Notification.Action>()
        n.actions?.let { all.addAll(it) }
        @Suppress("DEPRECATION")
        all.addAll(Notification.WearableExtender(n).actions)
        return all.firstOrNull { a ->
            a.actionIntent != null && a.remoteInputs?.any { it.allowFreeFormInput } == true
        }
    }

    private fun lastMessage(extras: Bundle): String? {
        @Suppress("DEPRECATION")
        val msgs = extras.getParcelableArray("android.messages")
        if (msgs != null && msgs.isNotEmpty()) {
            val last = msgs[msgs.size - 1] as? Bundle
            last?.getCharSequence("text")?.let { return it.toString() }
        }
        return extras.getCharSequence(Notification.EXTRA_TEXT)?.toString()
    }

    private fun jsonArrayContains(arr: JSONArray?, value: String): Boolean {
        if (arr == null) return false
        for (i in 0 until arr.length()) if (arr.optString(i) == value) return true
        return false
    }
}
