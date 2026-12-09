package com.flowphone.flowphone

import android.content.ComponentName
import android.content.Intent
import android.provider.Settings
import android.util.Base64
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.android.FlutterActivity
import io.flutter.plugin.common.MethodChannel
import java.security.KeyStore
import javax.crypto.Cipher
import javax.crypto.KeyGenerator
import javax.crypto.SecretKey
import javax.crypto.spec.GCMParameterSpec

class MainActivity : FlutterActivity() {
    private val channelName = "com.flowphone.flowphone/auto_reply"
    private val keyAlias = "autoreply-api-key-v1"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "hasNotificationAccess" -> result.success(hasNotificationAccess())
                    "openNotificationSettings" -> {
                        startActivity(Intent(Settings.ACTION_NOTIFICATION_LISTENER_SETTINGS))
                        result.success(null)
                    }
                    "hasApiKey" -> result.success(
                        getSharedPreferences("auto_reply_secure", MODE_PRIVATE)
                            .contains("api_key")
                    )
                    "getApiKeyProvider" -> result.success(
                        getSharedPreferences("auto_reply_secure", MODE_PRIVATE)
                            .getString("api_provider", null)
                    )
                    "saveApiKey" -> {
                        val apiKey = call.argument<String>("apiKey")?.trim()
                        if (apiKey.isNullOrEmpty()) {
                            result.error("INVALID_KEY", "La clé API est vide.", null)
                        } else {
                            try {
                                val encrypted = encrypt(apiKey)
                                getSharedPreferences("auto_reply_secure", MODE_PRIVATE)
                                    .edit()
                                    .putString("api_key", encrypted)
                                    .putString("api_provider", call.argument<String>("provider"))
                                    .apply()
                                result.success(null)
                            } catch (exception: Exception) {
                                result.error("KEY_STORAGE_FAILED", exception.message, null)
                            }
                        }
                    }
                    "deleteApiKey" -> {
                        getSharedPreferences("auto_reply_secure", MODE_PRIVATE)
                            .edit()
                            .remove("api_key")
                            .remove("api_provider")
                            .apply()
                        result.success(null)
                    }
                    "getStats" -> {
                        val prefs = getSharedPreferences("FlutterSharedPreferences", MODE_PRIVATE)
                        val history = prefs.getString("flutter.autoreply.history.v1", "[]")
                        val today = java.text.SimpleDateFormat("yyyy-MM-dd", java.util.Locale.ROOT)
                            .format(java.util.Date())
                        val count = prefs.getInt("flutter.autoreply.count.$today", 0)
                        val recent = history?.let {
                            try {
                                org.json.JSONArray(it).let { array ->
                                    (0 until array.length()).map { index -> array.getJSONObject(index).toMap() }
                                }
                            } catch (_: Exception) {
                                emptyList<Map<String, Any>>()
                            }
                        } ?: emptyList<Map<String, Any>>()
                        result.success(mapOf("sentToday" to count, "history" to recent))
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun hasNotificationAccess(): Boolean {
        val enabled = Settings.Secure.getString(
            contentResolver,
            "enabled_notification_listeners"
        ) ?: return false
        val component = ComponentName(this, AutoReplyNotificationService::class.java).flattenToString()
        return enabled.split(':').any { it.equals(component, ignoreCase = true) }
    }

    private fun encrypt(value: String): String {
        val keyStore = KeyStore.getInstance("AndroidKeyStore").apply { load(null) }
        val key = if (keyStore.containsAlias(keyAlias)) {
            keyStore.getKey(keyAlias, null) as SecretKey
        } else {
            KeyGenerator.getInstance("AES", "AndroidKeyStore").run {
                init(
                    android.security.keystore.KeyGenParameterSpec.Builder(
                        keyAlias,
                        android.security.keystore.KeyProperties.PURPOSE_ENCRYPT or
                            android.security.keystore.KeyProperties.PURPOSE_DECRYPT
                    )
                        .setBlockModes(android.security.keystore.KeyProperties.BLOCK_MODE_GCM)
                        .setEncryptionPaddings(android.security.keystore.KeyProperties.ENCRYPTION_PADDING_NONE)
                        .setRandomizedEncryptionRequired(true)
                        .build()
                )
                generateKey()
            }
        }
        val cipher = Cipher.getInstance("AES/GCM/NoPadding")
        cipher.init(Cipher.ENCRYPT_MODE, key)
        val encrypted = cipher.doFinal(value.toByteArray(Charsets.UTF_8))
        return Base64.encodeToString(cipher.iv + encrypted, Base64.NO_WRAP)
    }
}

private fun org.json.JSONObject.toMap(): Map<String, Any> {
    val values = mutableMapOf<String, Any>()
    val keys = keys()
    while (keys.hasNext()) {
        val key = keys.next()
        val value = opt(key)
        if (value != null && value != org.json.JSONObject.NULL) values[key] = value
    }
    return values
}

internal fun decryptApiKey(context: android.content.Context): String? {
    val encoded = context.getSharedPreferences("auto_reply_secure", android.content.Context.MODE_PRIVATE)
        .getString("api_key", null) ?: return null
    val payload = Base64.decode(encoded, Base64.NO_WRAP)
    if (payload.size <= 12) return null
    val keyStore = KeyStore.getInstance("AndroidKeyStore").apply { load(null) }
    val key = keyStore.getKey("autoreply-api-key-v1", null) as? SecretKey ?: return null
    val cipher = Cipher.getInstance("AES/GCM/NoPadding")
    cipher.init(Cipher.DECRYPT_MODE, key, GCMParameterSpec(128, payload.copyOfRange(0, 12)))
    return String(cipher.doFinal(payload.copyOfRange(12, payload.size)), Charsets.UTF_8)
}
