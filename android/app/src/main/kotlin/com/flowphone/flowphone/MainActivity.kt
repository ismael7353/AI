package com.flowphone.flowphone

import android.content.ComponentName
import android.content.Intent
import android.provider.Settings
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.android.FlutterActivity
import io.flutter.plugin.common.MethodChannel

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
                    "isProviderQuotaBlocked" -> result.success(
                        AiQuotaGuard.isBlocked(
                            this,
                            call.argument<String>("provider").orEmpty()
                        )
                    )
                    "clearProviderQuotaBlock" -> {
                        val provider = call.argument<String>("provider").orEmpty()
                        if (provider !in setOf("OpenAI", "Gemini", "OpenRouter")) {
                            result.error(
                                "INVALID_PROVIDER",
                                "Fournisseur IA non pris en charge.",
                                null
                            )
                        } else if (!AiQuotaGuard.clear(this, provider)) {
                            result.error(
                                "QUOTA_BLOCK_CLEAR_FAILED",
                                "Impossible de réactiver le fournisseur sur cet appareil.",
                                null
                            )
                        } else {
                            result.success(null)
                        }
                    }
                    "saveApiKey" -> {
                        val apiKey = call.argument<String>("apiKey")?.trim()
                        val provider = call.argument<String>("provider").orEmpty()
                        if (apiKey.isNullOrEmpty()) {
                            result.error("INVALID_KEY", "La clé API est vide.", null)
                        } else if (provider == "OpenRouter" &&
                            !Regex("^sk-or-v1-[0-9a-f]{64}$").matches(apiKey)
                        ) {
                            result.error(
                                "INVALID_KEY",
                                "Clé OpenRouter invalide. Utilisez une clé API sk-or-v1- créée dans openrouter.ai/keys, pas un jeton JWT temporaire.",
                                null
                            )
                        } else {
                            try {
                                val encrypted = encrypt(apiKey)
                                getSharedPreferences("auto_reply_secure", MODE_PRIVATE)
                                    .edit()
                                    .putString("api_key", encrypted)
                                    .putString("api_provider", provider)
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
                    "saveSupabaseConfig" -> {
                        try {
                            SupabaseConversationStore.saveConfiguration(
                                this,
                                call.argument<String>("url").orEmpty(),
                                call.argument<String>("apiKey").orEmpty()
                            )
                            result.success(null)
                        } catch (exception: IllegalArgumentException) {
                            result.error("INVALID_SUPABASE_CONFIG", exception.message, null)
                        } catch (exception: Exception) {
                            result.error("SUPABASE_CONFIG_FAILED", exception.message, null)
                        }
                    }
                    "getSupabaseStatus" -> {
                        try {
                            result.success(SupabaseConversationStore.status(this))
                        } catch (exception: Exception) {
                            result.error("SUPABASE_STATUS_FAILED", exception.message, null)
                        }
                    }
                    "testSupabaseConnection" -> {
                        Thread {
                            try {
                                SupabaseConversationStore.testConnection(this)
                                runOnUiThread {
                                    result.success(
                                        mapOf(
                                            "reachable" to true,
                                            "message" to "Lecture de la table conversation_messages autorisée."
                                        )
                                    )
                                }
                            } catch (exception: Exception) {
                                runOnUiThread {
                                    result.error(
                                        "SUPABASE_READ_TEST_FAILED",
                                        exception.message ?: "La lecture Supabase a échoué.",
                                        null
                                    )
                                }
                            }
                        }.start()
                    }
                    "authenticateSupabase" -> {
                        val email = call.argument<String>("email").orEmpty()
                        val password = call.argument<String>("password").orEmpty()
                        val createAccount = call.argument<Boolean>("createAccount") ?: false
                        Thread {
                            try {
                                val response = SupabaseConversationStore.authenticate(
                                    this,
                                    email,
                                    password,
                                    createAccount
                                )
                                runOnUiThread { result.success(response) }
                            } catch (exception: Exception) {
                                runOnUiThread {
                                    result.error(
                                        "SUPABASE_AUTH_FAILED",
                                        exception.message ?: "Échec de l’authentification Supabase.",
                                        null
                                    )
                                }
                            }
                        }.start()
                    }
                    "signOutSupabase" -> {
                        Thread {
                            try {
                                SupabaseConversationStore.signOut(this)
                                runOnUiThread { result.success(null) }
                            } catch (exception: Exception) {
                                runOnUiThread {
                                    result.error(
                                        "SUPABASE_SIGN_OUT_FAILED",
                                        exception.message ?: "Échec de la déconnexion Supabase.",
                                        null
                                    )
                                }
                            }
                        }.start()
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
                    "getDiscoveredContacts" -> {
                        result.success(AutoReplyContacts.list(this))
                    }
                    "suggestReplyFromScreenshot" -> {
                        val imagePath = call.argument<String>("imagePath")
                        val extraContext = call.argument<String>("context").orEmpty()
                        if (imagePath.isNullOrBlank()) {
                            result.error(
                                "IMAGE_REQUIRED",
                                "Choisissez une capture d’écran.",
                                null
                            )
                        } else {
                            Thread {
                                try {
                                    val reply = ScreenshotReplyGenerator.generate(
                                        this,
                                        imagePath,
                                        extraContext
                                    )
                                    runOnUiThread { result.success(reply) }
                                } catch (exception: Exception) {
                                    runOnUiThread {
                                        result.error(
                                            "SCREENSHOT_REPLY_FAILED",
                                            exception.message ?: "La génération a échoué.",
                                            null
                                        )
                                    }
                                }
                            }.start()
                        }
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

    private fun encrypt(value: String): String =
        SecureValueStore.encrypt(keyAlias, value)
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
    return SecureValueStore.decrypt("autoreply-api-key-v1", encoded)
}
