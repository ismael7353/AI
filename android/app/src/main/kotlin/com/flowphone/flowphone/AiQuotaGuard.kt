package com.flowphone.flowphone

import android.content.Context
import java.util.Locale

internal object AiQuotaGuard {
    private const val preferencesName = "auto_reply_secure"
    private const val preferencePrefix = "ai_quota_blocked."
    private val supportedProviders = setOf("OpenAI", "Gemini", "OpenRouter")

    fun shouldBlock(provider: String, status: Int): Boolean =
        status == 429 ||
            (provider == "OpenRouter" && status == 401)

    fun isBlocked(context: Context, provider: String): Boolean {
        if (provider !in supportedProviders) return false
        return context.applicationContext
            .getSharedPreferences(preferencesName, Context.MODE_PRIVATE)
            .getBoolean(preferenceKey(provider), false)
    }

    fun block(context: Context, provider: String): Boolean {
        if (provider !in supportedProviders) return false
        return context.applicationContext
            .getSharedPreferences(preferencesName, Context.MODE_PRIVATE)
            .edit()
            .putBoolean(preferenceKey(provider), true)
            .commit()
    }

    fun clear(context: Context, provider: String): Boolean {
        if (provider !in supportedProviders) return false
        return context.applicationContext
            .getSharedPreferences(preferencesName, Context.MODE_PRIVATE)
            .edit()
            .remove(preferenceKey(provider))
            .commit()
    }

    private fun preferenceKey(provider: String): String =
        preferencePrefix + provider.lowercase(Locale.ROOT)
}
