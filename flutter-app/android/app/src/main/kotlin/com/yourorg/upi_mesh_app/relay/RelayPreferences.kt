package com.yourorg.upi_mesh_app.relay

import android.content.Context
import java.util.UUID

object RelayPreferences {
    private const val PREFS = "relay_pay_prefs"
    private const val KEY_BASE_URL = "base_url"
    private const val KEY_NODE_ID = "bridge_node_id"
    private const val KEY_PINNED_RSA_B64 = "pinned_rsa_b64"
    private const val KEY_PINNED_RSA_SHA256 = "pinned_rsa_sha256"
    private const val KEY_GATEWAY_MODE = "gateway_mode"
    private const val KEY_GATEWAY_PHONE = "gateway_phone"
    private const val KEY_SERVICE_ENABLED = "service_enabled"

    private fun prefs(context: Context) =
        context.applicationContext.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    fun getBaseUrl(context: Context): String =
        prefs(context).getString(KEY_BASE_URL, "http://10.0.2.2:8081") ?: "http://10.0.2.2:8081"

    fun setBaseUrl(context: Context, url: String) {
        prefs(context).edit().putString(KEY_BASE_URL, url.trimEnd('/')).apply()
    }

    fun getNodeId(context: Context): String {
        val p = prefs(context)
        val existing = p.getString(KEY_NODE_ID, null)
        if (existing != null) return existing
        val generated = UUID.randomUUID().toString()
        p.edit().putString(KEY_NODE_ID, generated).apply()
        return generated
    }

    fun getPinnedServerKeyBase64(context: Context): String? =
        prefs(context).getString(KEY_PINNED_RSA_B64, null)

    fun getPinnedServerKeySha256(context: Context): String? =
        prefs(context).getString(KEY_PINNED_RSA_SHA256, null)

    fun setPinnedServerKey(context: Context, base64: String, sha256Hex: String) {
        prefs(context).edit()
            .putString(KEY_PINNED_RSA_B64, base64)
            .putString(KEY_PINNED_RSA_SHA256, sha256Hex)
            .apply()
    }

    fun clearPinnedServerKey(context: Context) {
        prefs(context).edit()
            .remove(KEY_PINNED_RSA_B64)
            .remove(KEY_PINNED_RSA_SHA256)
            .apply()
    }

    fun isGatewayMode(context: Context): Boolean =
        prefs(context).getBoolean(KEY_GATEWAY_MODE, false)

    fun setGatewayMode(context: Context, enabled: Boolean) {
        prefs(context).edit().putBoolean(KEY_GATEWAY_MODE, enabled).apply()
    }

    fun getGatewayPhone(context: Context): String =
        prefs(context).getString(KEY_GATEWAY_PHONE, "") ?: ""

    fun setGatewayPhone(context: Context, phone: String) {
        prefs(context).edit().putString(KEY_GATEWAY_PHONE, phone.trim()).apply()
    }

    fun isServiceEnabled(context: Context): Boolean =
        prefs(context).getBoolean(KEY_SERVICE_ENABLED, true)

    fun setServiceEnabled(context: Context, enabled: Boolean) {
        prefs(context).edit().putBoolean(KEY_SERVICE_ENABLED, enabled).apply()
    }
}
