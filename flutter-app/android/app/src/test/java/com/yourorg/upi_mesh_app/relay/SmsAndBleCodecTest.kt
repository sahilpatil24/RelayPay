package com.yourorg.upi_mesh_app.relay

import org.junit.Assert.*
import org.junit.Test

class SmsAndBleCodecTest {

    @Test
    fun smsColonDelimiterRoundTripsPacketAndReceipt() {
        val encoded = SmsCodec.encodePacket(
            version = 1,
            txId = "tx-123",
            keyId = "k_abc",
            fundingSource = "OFFLINE_WALLET",
            createdAt = 1000L,
            expiresAt = 2000L,
            maxHops = 5,
            hopCount = 2,
            ciphertext = "QUJD+ZGVm/123==",
            signature = "U0lH+MTIz=="
        )
        assertFalse(encoded.contains("|"))
        val decoded = SmsCodec.decodePacket(encoded)
        assertNotNull(decoded)
        assertEquals("tx-123", decoded!!.txId)
        assertEquals("OFFLINE_WALLET", decoded.fundingSource)
        assertEquals(2, decoded.hopCount)
        assertEquals("QUJD+ZGVm/123==", decoded.ciphertext)

        val receiptEnc = SmsCodec.encodeReceipt(1, "tx-123", "hash99", "SETTLED", null, 3000L, "SIG==")
        val receiptDec = SmsCodec.decodeReceipt(receiptEnc)
        assertNotNull(receiptDec)
        assertEquals("SETTLED", receiptDec!!.status)
        assertNull(receiptDec.reasonCode)
    }

    @Test
    fun bleFrameCodecReassemblesEvenWithOutOfOrderChunks() {
        val payload = """{"txId":"tx-1","amount":"hidden"}""".toByteArray(Charsets.UTF_8)
        val frames = BleFrameCodec.framesForPacketJson("tx-1", payload)
        assertTrue(frames.size >= 3)

        val reassembler = BleFrameCodec.Reassembler()
        assertNull(reassembler.onFrame(frames[0])) // META
        // Deliver chunks in reverse order if multiple
        for (i in frames.size - 2 downTo 1) {
            assertNull(reassembler.onFrame(frames[i]))
        }
        val res = reassembler.onFrame(frames.last()) // COMPLETE
        assertTrue(res is BleFrameCodec.Reassembler.Result.PacketJson)
        assertEquals("tx-1", (res as BleFrameCodec.Reassembler.Result.PacketJson).txId)
    }
}
