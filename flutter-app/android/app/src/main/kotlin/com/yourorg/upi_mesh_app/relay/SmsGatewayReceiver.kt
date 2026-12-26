package com.yourorg.upi_mesh_app.relay

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.provider.Telephony
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import org.json.JSONObject

class SmsGatewayReceiver : BroadcastReceiver() {

    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action != Telephony.Sms.Intents.SMS_RECEIVED_ACTION) return
        val messages = Telephony.Sms.Intents.getMessagesFromIntent(intent)
        if (messages.isNullOrEmpty()) return

        // Group multipart PDUs by originating address
        val bySender = linkedMapOf<String, StringBuilder>()
        for (msg in messages) {
            val sender = msg.originatingAddress ?: "unknown"
            bySender.getOrPut(sender) { StringBuilder() }.append(msg.messageBody ?: "")
        }

        val pendingResult = goAsync()
        CoroutineScope(Dispatchers.IO).launch {
            try {
                val db = RelayDatabase.getInstance(context).relayDao()
                for ((senderPhone, sb) in bySender) {
                    val body = sb.toString().trim()
                    if (body.startsWith("${SmsCodec.PACKET_PREFIX}:")) {
                        if (!RelayPreferences.isGatewayMode(context)) continue
                        val decoded = SmsCodec.decodePacket(body) ?: continue
                        // SMS accepts only OFFLINE_WALLET
                        if (decoded.fundingSource != "OFFLINE_WALLET") continue
                        if (System.currentTimeMillis() > decoded.expiresAt) continue

                        if (!db.isSeen(decoded.txId)) {
                            db.markSeen(SeenPacketEntity(decoded.txId, System.currentTimeMillis(), decoded.expiresAt))
                            val entity = PacketEntity(
                                txId = decoded.txId,
                                version = decoded.version,
                                keyId = decoded.keyId,
                                fundingSource = decoded.fundingSource,
                                createdAt = decoded.createdAt,
                                expiresAt = decoded.expiresAt,
                                maxHops = decoded.maxHops,
                                hopCount = decoded.hopCount,
                                ciphertext = decoded.ciphertext,
                                signature = decoded.signature,
                                direction = "RELAYED",
                                route = "sms",
                                status = "PENDING",
                                localAmount = null,
                                localCounterparty = null,
                                localRemarks = null,
                                originatingPhone = senderPhone
                            )
                            db.insertPacketIgnore(entity)
                            RelayEventBus.emit("gateway_sms_received", mapOf("txId" to decoded.txId, "from" to senderPhone))
                            RelayUploadWorker.uploadAllPending(context)
                        }
                    } else if (body.startsWith("${SmsCodec.RECEIPT_PREFIX}:")) {
                        val receipt = SmsCodec.decodeReceipt(body) ?: continue
                        val existing = db.getPacket(receipt.txId) ?: continue
                        val receiptJson = JSONObject().apply {
                            put("version", receipt.version)
                            put("txId", receipt.txId)
                            put("packetHash", receipt.packetHash)
                            put("status", receipt.status)
                            put("reasonCode", receipt.reasonCode ?: JSONObject.NULL)
                            put("settledAt", receipt.settledAt)
                            put("receiptSignature", receipt.receiptSignature)
                        }.toString()
                        if (RelayUploadWorker.verifyReceiptSignature(context, receiptJson)) {
                            db.updatePacket(
                                existing.copy(
                                    status = receipt.status,
                                    lastError = receipt.reasonCode,
                                    receiptJson = receiptJson,
                                    updatedAt = System.currentTimeMillis()
                                )
                            )
                            RelayEventBus.emit("receipt_received", mapOf("txId" to receipt.txId, "status" to receipt.status, "via" to "sms"))
                        }
                    }
                }
            } finally {
                pendingResult.finish()
            }
        }
    }
}
