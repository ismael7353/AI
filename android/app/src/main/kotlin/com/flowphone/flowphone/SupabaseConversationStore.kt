package com.flowphone.flowphone

import android.content.Context
import android.util.Base64
import org.json.JSONArray
import org.json.JSONObject
import java.net.HttpURLConnection
import java.net.URL
import java.net.URLEncoder
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

internal data class ConversationMessage(
    val direction: String,
    val body: String,
    val messageAt: String
)

internal class DuplicateConversationMessageException : Exception()

internal object SupabaseConversationStore {
    private const val securePreferences = "auto_reply_secure"
    private const val configKey = "supabase_config"
    private const val sessionKey = "supabase_session"
    private const val configAlias = "autoreply-supabase-config-v1"
    private const val sessionAlias = "autoreply-supabase-session-v1"
    private const val maxContextMessages = 6

    fun saveConfiguration(context: Context, rawUrl: String, rawApiKey: String) {
        val url = rawUrl.trim().trimEnd('/')
        val apiKey = rawApiKey.trim()
        val parsed = try {
            URL(url)
        } catch (_: Exception) {
            throw IllegalArgumentException("L’URL Supabase est invalide.")
        }
        if (parsed.protocol != "https" || parsed.host.isNullOrBlank() ||
            parsed.path.isNotEmpty() && parsed.path != "/" ||
            parsed.userInfo != null || parsed.query != null || parsed.ref != null
        ) {
            throw IllegalArgumentException("Utilisez l’URL HTTPS de votre projet Supabase.")
        }
        if (apiKey.isBlank() ||
            (!apiKey.startsWith("sb_publishable_") && !apiKey.startsWith("eyJ"))
        ) {
            throw IllegalArgumentException(
                "La clé doit être la clé publique anon/publishable, jamais service_role."
            )
        }
        val keyParts = apiKey.split('.')
        if (apiKey.startsWith("eyJ") && keyParts.size != 3) {
            throw IllegalArgumentException("La clé JWT publique Supabase est invalide.")
        }
        if (keyParts.size == 3) {
            val claims = try {
                JSONObject(
                    String(
                        Base64.decode(
                            keyParts[1],
                            Base64.URL_SAFE or Base64.NO_PADDING or Base64.NO_WRAP
                        ),
                        Charsets.UTF_8
                    )
                )
            } catch (_: Exception) {
                throw IllegalArgumentException("La clé JWT publique Supabase est invalide.")
            }
            if (claims.optString("role") in listOf("service_role", "supabase_admin")) {
                throw IllegalArgumentException(
                    "N’utilisez jamais une clé service_role ou administrateur dans l’application."
                )
            }
        }

        val preferences = context.getSharedPreferences(securePreferences, Context.MODE_PRIVATE)
        val previous = readConfig(context)
        val next = JSONObject().put("url", url).put("apiKey", apiKey)
        val encrypted = SecureValueStore.encrypt(configAlias, next.toString())
        val editor = preferences.edit().putString(configKey, encrypted)
        if (previous?.optString("url") != url || previous?.optString("apiKey") != apiKey) {
            editor.remove(sessionKey)
        }
        editor.apply()
    }

    fun status(context: Context): Map<String, Any?> {
        val config = readConfig(context)
        val session = readSession(context)
        return mapOf(
            "configured" to (config != null),
            "signedIn" to (session != null),
            "email" to session?.optString("email")?.takeIf(String::isNotBlank)
        )
    }

    fun authenticate(
        context: Context,
        email: String,
        password: String,
        createAccount: Boolean
    ): Map<String, Any> {
        val config = readConfig(context)
            ?: throw IllegalStateException("Enregistrez d’abord la configuration Supabase.")
        if (email.isBlank() || password.isBlank()) {
            throw IllegalArgumentException("Saisissez votre adresse e-mail et votre mot de passe.")
        }
        val path = if (createAccount) "/auth/v1/signup" else "/auth/v1/token?grant_type=password"
        val response = request(
            config,
            path,
            "POST",
            JSONObject().put("email", email.trim()).put("password", password).toString()
        )
        val accessToken = if (response.isNull("access_token")) "" else response.optString("access_token")
        val refreshToken = if (response.isNull("refresh_token")) "" else response.optString("refresh_token")
        if (accessToken.isBlank() || refreshToken.isBlank()) {
            if (createAccount) {
                return mapOf(
                    "signedIn" to false,
                    "message" to "Compte créé. Confirmez votre adresse e-mail, puis connectez-vous."
                )
            }
            throw IllegalStateException("Supabase n’a pas renvoyé de session valide.")
        }
        saveSession(context, response, email.trim())
        return mapOf("signedIn" to true, "message" to "Connexion Supabase réussie.")
    }

    fun signOut(context: Context) {
        val session = readSession(context)
        val config = readConfig(context)
        if (session != null && config != null) {
            try {
                request(
                    config,
                    "/auth/v1/logout",
                    "POST",
                    null,
                    session.optString("accessToken")
                )
            } finally {
                context.getSharedPreferences(securePreferences, Context.MODE_PRIVATE)
                    .edit().remove(sessionKey).apply()
            }
        } else {
            context.getSharedPreferences(securePreferences, Context.MODE_PRIVATE)
                .edit().remove(sessionKey).apply()
        }
    }

    fun storeIncomingAndLoadContext(
        context: Context,
        sourcePackage: String,
        conversationId: String,
        contact: String,
        eventId: String,
        message: String,
        messageTimestamp: Long
    ): List<ConversationMessage> {
        val config = readConfig(context)
            ?: throw IllegalStateException("La configuration Supabase est manquante.")
        val accessToken = accessToken(context, config)
        val inserted = insertMessage(
            config,
            accessToken,
            sourcePackage,
            conversationId,
            contact,
            eventId,
            "incoming",
            message.take(4000),
            messageTimestamp
        )
        if (!inserted) throw DuplicateConversationMessageException()

        val since = isoTimestamp(System.currentTimeMillis() - 30L * 24 * 60 * 60 * 1000)
        val query = listOf(
            "select=direction,body,message_at",
            "source_package=eq.${encode(sourcePackage)}",
            "conversation_id=eq.${encode(conversationId)}",
            "created_at=gte.${encode(since)}",
            "order=created_at.desc",
            "limit=$maxContextMessages"
        ).joinToString("&")
        val rows = request(
            config,
            "/rest/v1/conversation_messages?$query",
            "GET",
            null,
            accessToken
        ).optJSONArray("rows") ?: JSONArray()
        val messages = (0 until rows.length()).mapNotNull { index ->
            rows.optJSONObject(index)?.let { row ->
                val direction = row.optString("direction")
                val body = row.optString("body")
                if (direction !in listOf("incoming", "outgoing") || body.isBlank()) {
                    null
                } else {
                    ConversationMessage(direction, body, row.optString("message_at"))
                }
            }
        }.asReversed()
        return boundContext(messages)
    }

    fun storeOutgoing(
        context: Context,
        sourcePackage: String,
        conversationId: String,
        contact: String,
        eventId: String,
        reply: String
    ) {
        val config = readConfig(context)
            ?: throw IllegalStateException("La configuration Supabase est manquante.")
        val accessToken = accessToken(context, config)
        insertMessage(
            config,
            accessToken,
            sourcePackage,
            conversationId,
            contact,
            "reply:$eventId",
            "outgoing",
            reply.take(4000),
            System.currentTimeMillis()
        )
    }

    fun testConnection(context: Context) {
        val config = readConfig(context)
            ?: throw IllegalStateException("Enregistrez d’abord la configuration Supabase.")
        val token = accessToken(context, config)
        request(
            config,
            "/rest/v1/conversation_messages?select=event_id&limit=1",
            "GET",
            null,
            token
        )
    }

    private fun boundContext(messages: List<ConversationMessage>): List<ConversationMessage> {
        var remaining = 4000
        val result = mutableListOf<ConversationMessage>()
        for (message in messages.asReversed()) {
            if (remaining <= 0) break
            val body = message.body.takeLast(remaining)
            result.add(message.copy(body = body))
            remaining -= body.length
        }
        return result.asReversed()
    }

    private fun insertMessage(
        config: JSONObject,
        accessToken: String,
        sourcePackage: String,
        conversationId: String,
        contact: String,
        eventId: String,
        direction: String,
        body: String,
        messageTimestamp: Long
    ): Boolean {
        val payload = JSONObject()
            .put("event_id", eventId)
            .put("source_package", sourcePackage)
            .put("conversation_id", conversationId)
            .put("contact", contact.take(255))
            .put("direction", direction)
            .put("body", body)
            .put("message_at", isoTimestamp(messageTimestamp))
        val response = request(
            config,
            "/rest/v1/conversation_messages",
            "POST",
            payload.toString(),
            accessToken,
            "resolution=ignore-duplicates,return=representation"
        )
        return (response.optJSONArray("rows")?.length() ?: 0) > 0
    }

    private fun accessToken(context: Context, config: JSONObject): String {
        val session = readSession(context)
            ?: throw IllegalStateException("Connectez-vous à Supabase pour utiliser la mémoire.")
        val token = session.optString("accessToken")
        if (session.optLong("expiresAt") > System.currentTimeMillis() + 60_000L) return token

        val refreshed = request(
            config,
            "/auth/v1/token?grant_type=refresh_token",
            "POST",
            JSONObject().put("refresh_token", session.optString("refreshToken")).toString()
        )
        saveSession(context, refreshed, session.optString("email"))
        return refreshed.optString("access_token").takeIf(String::isNotBlank)
            ?: throw IllegalStateException("La session Supabase a expiré. Reconnectez-vous.")
    }

    private fun saveSession(context: Context, response: JSONObject, email: String) {
        val expiresAt = response.optLong("expires_at").takeIf { it > 0L }
            ?: (System.currentTimeMillis() + response.optLong("expires_in", 3600L) * 1000L)
        val session = JSONObject()
            .put("accessToken", response.optString("access_token"))
            .put("refreshToken", response.optString("refresh_token"))
            .put("expiresAt", expiresAt)
            .put("email", response.optJSONObject("user")?.optString("email")?.takeIf(String::isNotBlank) ?: email)
        val encrypted = SecureValueStore.encrypt(sessionAlias, session.toString())
        context.getSharedPreferences(securePreferences, Context.MODE_PRIVATE)
            .edit().putString(sessionKey, encrypted).apply()
    }

    private fun readConfig(context: Context): JSONObject? = readEncrypted(
        context,
        configKey,
        configAlias
    )

    private fun readSession(context: Context): JSONObject? = readEncrypted(
        context,
        sessionKey,
        sessionAlias
    )

    private fun readEncrypted(context: Context, key: String, alias: String): JSONObject? {
        val encrypted = context.getSharedPreferences(securePreferences, Context.MODE_PRIVATE)
            .getString(key, null) ?: return null
        return SecureValueStore.decrypt(alias, encrypted)?.let(::JSONObject)
    }

    private fun request(
        config: JSONObject,
        path: String,
        method: String,
        body: String?,
        accessToken: String? = null,
        prefer: String? = null
    ): JSONObject {
        val url = URL(config.getString("url") + path)
        val connection = url.openConnection() as HttpURLConnection
        try {
            connection.requestMethod = method
            connection.connectTimeout = 15_000
            connection.readTimeout = 20_000
            connection.setRequestProperty("apikey", config.getString("apiKey"))
            if (prefer != null) connection.setRequestProperty("Prefer", prefer)
            if (accessToken != null) {
                connection.setRequestProperty("Authorization", "Bearer $accessToken")
            }
            connection.setRequestProperty("Accept", "application/json")
            if (body != null) {
                connection.doOutput = true
                connection.setRequestProperty("Content-Type", "application/json")
                connection.outputStream.use { stream ->
                    stream.write(body.toByteArray(Charsets.UTF_8))
                }
            }
            val status = connection.responseCode
            val responseText = (if (status in 200..299) connection.inputStream else connection.errorStream)
                ?.bufferedReader(Charsets.UTF_8)
                ?.use { it.readText() }
                .orEmpty()
            if (status !in 200..299) {
                val detail = try {
                    val error = JSONObject(responseText)
                    error.optString("msg").ifBlank {
                        error.optString("message").ifBlank {
                            error.optString("error_description").ifBlank { error.optString("error") }
                        }
                    }
                } catch (_: Exception) {
                    ""
                }.replace(Regex("\\s+"), " ").take(240)
                throw IllegalStateException(
                    "Supabase — erreur HTTP $status${if (detail.isBlank()) "." else " : $detail"}"
                )
            }
            return when {
                responseText.isBlank() -> JSONObject()
                responseText.trimStart().startsWith("[") ->
                    JSONObject().put("rows", JSONArray(responseText))
                else -> JSONObject(responseText)
            }
        } finally {
            connection.disconnect()
        }
    }

    private fun isoTimestamp(timestamp: Long): String =
        SimpleDateFormat("yyyy-MM-dd'T'HH:mm:ss.SSS'Z'", Locale.ROOT).apply {
            timeZone = java.util.TimeZone.getTimeZone("UTC")
        }.format(Date(timestamp))

    private fun encode(value: String): String =
        URLEncoder.encode(value, "UTF-8").replace("+", "%20")
}
