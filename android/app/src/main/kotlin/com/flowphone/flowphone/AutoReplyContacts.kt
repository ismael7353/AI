package com.flowphone.flowphone

import android.content.Context
import org.json.JSONArray
import org.json.JSONObject
import java.security.MessageDigest
import java.util.Locale

internal object AutoReplyContacts {
    private const val preferencesName = "FlutterSharedPreferences"
    private const val storageKey = "flutter.autoreply.discovered_contacts.v1"
    private const val maxContacts = 500

    fun identity(packageName: String, displayName: String): String {
        val normalized = displayName.trim().lowercase(Locale.ROOT)
        val digest = MessageDigest.getInstance("SHA-256")
            .digest("$packageName|$normalized".toByteArray(Charsets.UTF_8))
        return digest.joinToString("") { byte -> "%02x".format(byte) }
    }

    fun record(
        context: Context,
        packageName: String,
        displayName: String,
        seenAt: Long
    ): String? {
        val name = displayName.trim().take(120)
        if (name.isBlank()) return null
        val id = identity(packageName, name)
        val preferences = context.getSharedPreferences(preferencesName, Context.MODE_PRIVATE)
        val contacts = try {
            JSONArray(preferences.getString(storageKey, "[]"))
        } catch (_: Exception) {
            JSONArray()
        }
        val items = LinkedHashMap<String, JSONObject>()
        for (index in 0 until contacts.length()) {
            val item = contacts.optJSONObject(index) ?: continue
            val itemId = item.optString("id")
            if (itemId.isNotBlank()) items[itemId] = item
        }
        items[id] = JSONObject()
            .put("id", id)
            .put("name", name)
            .put("packageName", packageName)
            .put("lastSeen", seenAt)
        val retained = items.values
            .sortedByDescending { it.optLong("lastSeen") }
            .take(maxContacts)
        val updated = JSONArray().apply { retained.forEach(::put) }
        preferences.edit().putString(storageKey, updated.toString()).apply()
        return id
    }

    fun list(context: Context): List<Map<String, Any>> {
        val raw = context.getSharedPreferences(preferencesName, Context.MODE_PRIVATE)
            .getString(storageKey, "[]")
        val contacts = try {
            JSONArray(raw)
        } catch (_: Exception) {
            JSONArray()
        }
        return (0 until contacts.length())
            .mapNotNull { contacts.optJSONObject(it) }
            .sortedByDescending { it.optLong("lastSeen") }
            .map {
                mapOf(
                    "id" to it.optString("id"),
                    "name" to it.optString("name"),
                    "packageName" to it.optString("packageName"),
                    "lastSeen" to it.optLong("lastSeen")
                )
            }
    }
}
