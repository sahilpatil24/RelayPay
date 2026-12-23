package com.yourorg.upi_mesh_app.relay

import org.json.JSONObject
import java.io.ByteArrayOutputStream
import java.nio.ByteBuffer
import java.security.MessageDigest

object BleFrameCodec {
    const val SERVICE_UUID = "6f1e0001-b5de-4c3c-8a9a-2e6f7a1c9d10"
    const val TRANSFER_CHAR_UUID = "6f1e0002-b5de-4c3c-8a9a-2e6f7a1c9d10"
    const val ACK_CHAR_UUID = "6f1e0003-b5de-4c3c-8a9a-2e6f7a1c9d10"

    const val TYPE_META: Byte = 0x00
    const val TYPE_CHUNK: Byte = 0x01
    const val TYPE_COMPLETE: Byte = 0x02
    const val TYPE_RECEIPT: Byte = 0x03
    const val TYPE_ACK: Byte = 0x10
    const val TYPE_NACK: Byte = 0x11

    const val CHUNK_PAYLOAD_SIZE = 180

    fun sha256Hex(bytes: ByteArray): String {
        val digest = MessageDigest.getInstance("SHA-256").digest(bytes)
        return digest.joinToString("") { "%02x".format(it) }
    }

    fun framesForPacketJson(txId: String, jsonBytes: ByteArray): List<ByteArray> {
        val checksum = sha256Hex(jsonBytes)
        val chunks = mutableListOf<ByteArray>()
        var offset = 0
        while (offset < jsonBytes.size) {
            val end = minOf(offset + CHUNK_PAYLOAD_SIZE, jsonBytes.size)
            chunks.add(jsonBytes.copyOfRange(offset, end))
            offset = end
        }
        if (chunks.isEmpty()) chunks.add(ByteArray(0))

        val metaJson = JSONObject().apply {
            put("txId", txId)
            put("totalChunks", chunks.size)
            put("totalBytes", jsonBytes.size)
            put("sha256", checksum)
        }.toString().toByteArray(Charsets.UTF_8)

        val frames = mutableListOf<ByteArray>()
        frames.add(byteArrayOf(TYPE_META) + metaJson)
        chunks.forEachIndexed { idx, chunk ->
            val header = ByteBuffer.allocate(5).put(TYPE_CHUNK).putInt(idx).array()
            frames.add(header + chunk)
        }
        frames.add(byteArrayOf(TYPE_COMPLETE) + txId.toByteArray(Charsets.UTF_8))
        return frames
    }

    fun frameForReceipt(receiptJson: String): ByteArray {
        return byteArrayOf(TYPE_RECEIPT) + receiptJson.toByteArray(Charsets.UTF_8)
    }

    fun ackFrame(txId: String): ByteArray = byteArrayOf(TYPE_ACK) + txId.toByteArray(Charsets.UTF_8)
    fun nackFrame(txId: String): ByteArray = byteArrayOf(TYPE_NACK) + txId.toByteArray(Charsets.UTF_8)

    class Reassembler {
        var txId: String? = null
        private var totalChunks: Int = 0
        private var expectedSha256: String? = null
        private val chunks = mutableMapOf<Int, ByteArray>()

        fun reset() {
            txId = null
            totalChunks = 0
            expectedSha256 = null
            chunks.clear()
        }

        sealed class Result {
            data class PacketJson(val txId: String, val json: String) : Result()
            data class ReceiptJson(val json: String) : Result()
            data class Corrupted(val txId: String?) : Result()
        }

        fun onFrame(frame: ByteArray): Result? {
            if (frame.isEmpty()) return null
            val type = frame[0]
            val body = frame.copyOfRange(1, frame.size)
            return when (type) {
                TYPE_META -> {
                    val obj = JSONObject(String(body, Charsets.UTF_8))
                    txId = obj.getString("txId")
                    totalChunks = obj.getInt("totalChunks")
                    expectedSha256 = obj.getString("sha256")
                    chunks.clear()
                    null
                }
                TYPE_CHUNK -> {
                    if (txId == null || body.size < 4) return null
                    val idx = ByteBuffer.wrap(body, 0, 4).int
                    chunks[idx] = body.copyOfRange(4, body.size)
                    null
                }
                TYPE_COMPLETE -> {
                    val id = txId ?: return null
                    if (chunks.size != totalChunks) {
                        reset()
                        return Result.Corrupted(id)
                    }
                    val out = ByteArrayOutputStream()
                    for (i in 0 until totalChunks) {
                        val c = chunks[i] ?: run {
                            reset()
                            return Result.Corrupted(id)
                        }
                        out.write(c)
                    }
                    val bytes = out.toByteArray()
                    if (sha256Hex(bytes) != expectedSha256) {
                        reset()
                        return Result.Corrupted(id)
                    }
                    reset()
                    Result.PacketJson(id, String(bytes, Charsets.UTF_8))
                }
                TYPE_RECEIPT -> Result.ReceiptJson(String(body, Charsets.UTF_8))
                else -> null
            }
        }
    }
}
