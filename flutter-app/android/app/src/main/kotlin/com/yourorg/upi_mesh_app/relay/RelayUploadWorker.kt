package com.yourorg.upi_mesh_app.relay

import android.content.Context
import android.util.Base64
import okhttp3.MediaType.Companion.toMediaType
import okhttp3.OkHttpClient
import okhttp3.Request
import okhttp3.RequestBody.Companion.toRequestBody
import org.json.JSONObject
import java.security.KeyFactory
import java.security.Signature
import java.security.spec.X509EncodedKeySpec
import java.util.concurrent.TimeUnit

object RelayUploadWorker {

    private val client = OkHttpClient.Builder()
        .connectTimeout(8, TimeUnit.SECONDS)
        .readTimeout(12, TimeUnit.SECONDS)
        .build()

    private val JSON_MEDIA = "application/json; charset=utf-8".toMediaType()

    fun verifyReceiptSignature(context: Context, receiptJson: String): Boolean {
        val serverKeyB64 = RelayPreferences.getPinnedServerKeyBase64(context) ?: return false
        return try {
            val obj = JSONObject(receiptJson)
            val version = obj.getInt("version")
            val txId = obj.getString("txId")
            val packetHash = obj.getString("packetHash")
            val status = obj.getString("status")
            val reasonCode = if (obj.isNull("reasonCode")) "" else obj.optString("reasonCode", "")
            val settledAt = obj.getLong("settledAt")
            val sigB64 = obj.getString("receiptSignature")

            val canonical = "RPR1|$version|$txId|$packetHash|$status|$reasonCode|$settledAt"
            val der = Base64.decode(serverKeyB64, Base64.DEFAULT)
            val pubKey = KeyFactory.getInstance("RSA").generatePublic(X509EncodedKeySpec(der))
            val sig = Signature.getInstance("SHA256withRSA")
            sig.initVerify(pubKey)
            sig.update(canonical.toByteArray(Charsets.UTF_8))
            sig.verify(Base64.decode(sigB64, Base64.DEFAULT))
        } catch (_: Exception) {
            false
        }
    }

    suspend fun uploadAllPending(context: Context) {
        val dao = RelayDatabase.getInstance(context).relayDao()
        val now = System.currentTimeMillis()
        dao.markExpired(now)

        val pending = dao.getPendingForUpload(now)
        val baseUrl = RelayPreferences.getBaseUrl(context)
        val nodeId = RelayPreferences.getNodeId(context)

        for (pkt in pending) {
            try {
                val bodyObj = JSONObject().apply {
                    put("version", pkt.version)
                    put("txId", pkt.txId)
                    put("keyId", pkt.keyId)
                    put("fundingSource", pkt.fundingSource)
                    put("createdAt", pkt.createdAt)
                    put("expiresAt", pkt.expiresAt)
                    put("maxHops", pkt.maxHops)
                    put("hopCount", pkt.hopCount)
                    put("ciphertext", pkt.ciphertext)
                    put("signature", pkt.signature)
                }
                val req = Request.Builder()
                    .url("$baseUrl/api/bridge/ingest")
                    .post(bodyObj.toString().toRequestBody(JSON_MEDIA))
                    .header("X-Bridge-Node-Id", nodeId)
                    .header("X-Hop-Count", pkt.hopCount.toString())
                    .header("X-Delivery-Route", pkt.route)
                    .build()

                client.newCall(req).execute().use { resp ->
                    if (!resp.isSuccessful) {
                        scheduleRetry(dao, pkt, "HTTP ${resp.code}")
                        continue
                    }
                    val respStr = resp.body?.string() ?: run {
                        scheduleRetry(dao, pkt, "empty_response")
                        continue
                    }
                    val json = JSONObject(respStr)
                    val outcome = json.optString("outcome", "INVALID")
                    val receiptObj = json.optJSONObject("receipt")

                    if (receiptObj != null) {
                        val receiptStr = receiptObj.toString()
                        if (verifyReceiptSignature(context, receiptStr)) {
                            dao.updatePacket(
                                pkt.copy(
                                    status = outcome,
                                    lastError = if (json.isNull("reason")) null else json.optString("reason"),
                                    receiptJson = receiptStr,
                                    updatedAt = System.currentTimeMillis()
                                )
                            )
                            RelayEventBus.emit("receipt_received", mapOf("txId" to pkt.txId, "status" to outcome, "via" to "http"))

                            // If received via SMS Gateway, send RPR1 SMS receipt reply back to sender
                            if (!pkt.originatingPhone.isNullOrBlank() && RelayPreferences.isGatewayMode(context)) {
                                val smsReceipt = SmsCodec.encodeReceipt(
                                    version = receiptObj.getInt("version"),
                                    txId = receiptObj.getString("txId"),
                                    packetHash = receiptObj.getString("packetHash"),
                                    status = receiptObj.getString("status"),
                                    reasonCode = if (receiptObj.isNull("reasonCode")) null else receiptObj.optString("reasonCode"),
                                    settledAt = receiptObj.getLong("settledAt"),
                                    receiptSignature = receiptObj.getString("receiptSignature")
                                )
                                SmsTransportBridge.sendMultipartText(context, pkt.originatingPhone, smsReceipt, pkt.txId)
                            }
                        } else {
                            scheduleRetry(dao, pkt, "invalid_receipt_signature")
                        }
                    } else if (outcome == "INVALID") {
                        val reason = json.optString("reason", "rejected")
                        dao.updatePacket(
                            pkt.copy(
                                status = "REJECTED",
                                lastError = reason,
                                updatedAt = System.currentTimeMillis()
                            )
                        )
                        RelayEventBus.emit("packet_rejected", mapOf("txId" to pkt.txId, "reason" to reason))
                    } else {
                        scheduleRetry(dao, pkt, "missing_receipt")
                    }
                }
            } catch (e: Exception) {
                scheduleRetry(dao, pkt, e.message ?: "network_error")
            }
        }

        // Also poll receipts for any SENT packets awaiting confirmation
        val sentPending = dao.getPendingSentForReceiptPoll(now)
        for (pkt in sentPending) {
            try {
                val req = Request.Builder()
                    .url("$baseUrl/api/transactions/${pkt.txId}/receipt")
                    .get()
                    .build()
                client.newCall(req).execute().use { resp ->
                    if (resp.code == 200) {
                        val json = JSONObject(resp.body?.string() ?: "{}")
                        val receiptObj = json.optJSONObject("receipt") ?: continue
                        val receiptStr = receiptObj.toString()
                        if (verifyReceiptSignature(context, receiptStr)) {
                            val status = receiptObj.getString("status")
                            dao.updatePacket(
                                pkt.copy(
                                    status = status,
                                    lastError = if (receiptObj.isNull("reasonCode")) null else receiptObj.optString("reasonCode"),
                                    receiptJson = receiptStr,
                                    updatedAt = System.currentTimeMillis()
                                )
                            )
                            RelayEventBus.emit("receipt_received", mapOf("txId" to pkt.txId, "status" to status, "via" to "poll"))
                        }
                    }
                }
            } catch (_: Exception) {
            }
        }
    }

    private suspend fun scheduleRetry(dao: RelayDao, pkt: PacketEntity, error: String) {
        val attempts = pkt.uploadAttempts + 1
        val backoffMs = minOf(300_000L, (15_000L * (1L shl minOf(attempts, 4))))
        dao.updatePacket(
            pkt.copy(
                uploadAttempts = attempts,
                nextRetryAt = System.currentTimeMillis() + backoffMs,
                lastError = error,
                updatedAt = System.currentTimeMillis()
            )
        )
    }
}
