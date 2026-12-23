package com.yourorg.upi_mesh_app.relay

import android.Manifest
import android.app.Activity
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.PackageManager
import android.os.Build
import android.telephony.ServiceState
import android.telephony.SmsManager
import android.telephony.TelephonyManager
import androidx.core.content.ContextCompat

object SmsTransportBridge {
    private const val ACTION_SMS_SENT = "com.yourorg.upi_mesh_app.SMS_SENT"

    fun isCellularAvailable(context: Context): Boolean {
        val hasPerm = ContextCompat.checkSelfPermission(
            context, Manifest.permission.READ_PHONE_STATE
        ) == PackageManager.PERMISSION_GRANTED
        val tm = context.getSystemService(Context.TELEPHONY_SERVICE) as? TelephonyManager ?: return false
        if (tm.simState != TelephonyManager.SIM_STATE_READY) return false
        if (hasPerm && Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val state = tm.serviceState?.state
            return state == ServiceState.STATE_IN_SERVICE
        }
        return tm.networkOperatorName?.isNotBlank() == true
    }

    fun sendMultipartText(context: Context, destinationPhone: String, text: String, txId: String): Boolean {
        if (ContextCompat.checkSelfPermission(context, Manifest.permission.SEND_SMS)
            != PackageManager.PERMISSION_GRANTED
        ) {
            return false
        }
        if (destinationPhone.isBlank()) return false

        return try {
            val smsManager = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                context.getSystemService(SmsManager::class.java)
            } else {
                @Suppress("DEPRECATION")
                SmsManager.getDefault()
            } ?: return false

            val parts = smsManager.divideMessage(text)
            val sentIntents = ArrayList<PendingIntent>(parts.size)
            for (i in parts.indices) {
                val intent = Intent(ACTION_SMS_SENT).apply {
                    putExtra("txId", txId)
                    putExtra("part", i)
                    putExtra("total", parts.size)
                }
                val pi = PendingIntent.getBroadcast(
                    context,
                    (txId.hashCode() * 31) + i,
                    intent,
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
                )
                sentIntents.add(pi)
            }

            registerSentReceiverOnce(context.applicationContext)
            smsManager.sendMultipartTextMessage(destinationPhone, null, parts, sentIntents, null)
            RelayEventBus.emit("sms_dispatched", mapOf("txId" to txId, "parts" to parts.size))
            true
        } catch (e: Exception) {
            RelayEventBus.emit("sms_failed", mapOf("txId" to txId, "reason" to (e.message ?: "send_error")))
            false
        }
    }

    @Volatile
    private var receiverRegistered = false

    private fun registerSentReceiverOnce(appContext: Context) {
        if (receiverRegistered) return
        synchronized(this) {
            if (receiverRegistered) return
            val receiver = object : BroadcastReceiver() {
                override fun onReceive(ctx: Context?, intent: Intent?) {
                    val txId = intent?.getStringExtra("txId") ?: return
                    val ok = resultCode == Activity.RESULT_OK
                    RelayEventBus.emit(
                        if (ok) "sms_sent_ack" else "sms_sent_error",
                        mapOf("txId" to txId, "resultCode" to resultCode)
                    )
                }
            }
            val filter = IntentFilter(ACTION_SMS_SENT)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                appContext.registerReceiver(receiver, filter, Context.RECEIVER_NOT_EXPORTED)
            } else {
                @Suppress("UnspecifiedRegisterReceiverFlag")
                appContext.registerReceiver(receiver, filter)
            }
            receiverRegistered = true
        }
    }
}
