package com.yourorg.upi_mesh_app.relay

/**
 * ':'-delimited SMS wire format (avoids '|' which costs 2 GSM-7 septets).
 * Base64 never contains ':', so ':' is collision-free.
 */
object SmsCodec {
    const val PACKET_PREFIX = "RP1"
    const val RECEIPT_PREFIX = "RPR1"

    data class DecodedPacket(
        val version: Int,
        val txId: String,
        val keyId: String,
        val fundingSource: String,
        val createdAt: Long,
        val expiresAt: Long,
        val maxHops: Int,
        val hopCount: Int,
        val ciphertext: String,
        val signature: String
    )

    data class DecodedReceipt(
        val version: Int,
        val txId: String,
        val packetHash: String,
        val status: String,
        val reasonCode: String?,
        val settledAt: Long,
        val receiptSignature: String
    )

    fun encodePacket(
        version: Int,
        txId: String,
        keyId: String,
        fundingSource: String,
        createdAt: Long,
        expiresAt: Long,
        maxHops: Int,
        hopCount: Int,
        ciphertext: String,
        signature: String
    ): String {
        return listOf(
            PACKET_PREFIX,
            version.toString(),
            txId,
            keyId,
            fundingSource,
            createdAt.toString(),
            expiresAt.toString(),
            maxHops.toString(),
            hopCount.toString(),
            ciphertext,
            signature
        ).joinToString(":")
    }

    fun decodePacket(body: String): DecodedPacket? {
        val parts = body.trim().split(":")
        if (parts.size != 11 || parts[0] != PACKET_PREFIX) return null
        return try {
            DecodedPacket(
                version = parts[1].toInt(),
                txId = parts[2],
                keyId = parts[3],
                fundingSource = parts[4],
                createdAt = parts[5].toLong(),
                expiresAt = parts[6].toLong(),
                maxHops = parts[7].toInt(),
                hopCount = parts[8].toInt(),
                ciphertext = parts[9],
                signature = parts[10]
            )
        } catch (_: Exception) {
            null
        }
    }

    fun encodeReceipt(
        version: Int,
        txId: String,
        packetHash: String,
        status: String,
        reasonCode: String?,
        settledAt: Long,
        receiptSignature: String
    ): String {
        return listOf(
            RECEIPT_PREFIX,
            version.toString(),
            txId,
            packetHash,
            status,
            reasonCode ?: "",
            settledAt.toString(),
            receiptSignature
        ).joinToString(":")
    }

    fun decodeReceipt(body: String): DecodedReceipt? {
        val parts = body.trim().split(":")
        if (parts.size != 8 || parts[0] != RECEIPT_PREFIX) return null
        return try {
            DecodedReceipt(
                version = parts[1].toInt(),
                txId = parts[2],
                packetHash = parts[3],
                status = parts[4],
                reasonCode = parts[5].ifEmpty { null },
                settledAt = parts[6].toLong(),
                receiptSignature = parts[7]
            )
        } catch (_: Exception) {
            null
        }
    }
}
