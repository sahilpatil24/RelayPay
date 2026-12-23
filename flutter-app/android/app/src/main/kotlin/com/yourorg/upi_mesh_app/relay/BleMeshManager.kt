package com.yourorg.upi_mesh_app.relay

import android.Manifest
import android.annotation.SuppressLint
import android.bluetooth.*
import android.bluetooth.le.*
import android.content.Context
import android.content.pm.PackageManager
import android.os.Build
import android.os.ParcelUuid
import androidx.core.content.ContextCompat
import kotlinx.coroutines.*
import org.json.JSONObject
import java.util.UUID
import java.util.concurrent.ConcurrentHashMap

@SuppressLint("MissingPermission")
class BleMeshManager(
    private val context: Context,
    private val scope: CoroutineScope
) {
    data class PeerInfo(
        val address: String,
        val name: String,
        val rssi: Int,
        val lastSeen: Long,
        val device: BluetoothDevice
    )

    private val bluetoothManager = context.getSystemService(Context.BLUETOOTH_SERVICE) as? BluetoothManager
    private val adapter: BluetoothAdapter? get() = bluetoothManager?.adapter

    private val discoveredPeers = ConcurrentHashMap<String, PeerInfo>()
    private val ackedPeersByTx = ConcurrentHashMap<String, MutableSet<String>>()
    private val reassemblersByDevice = ConcurrentHashMap<String, BleFrameCodec.Reassembler>()

    private var gattServer: BluetoothGattServer? = null
    private var scanning = false
    private var advertising = false

    private val serviceUuid = UUID.fromString(BleFrameCodec.SERVICE_UUID)
    private val transferCharUuid = UUID.fromString(BleFrameCodec.TRANSFER_CHAR_UUID)
    private val ackCharUuid = UUID.fromString(BleFrameCodec.ACK_CHAR_UUID)

    fun hasBlePermissions(): Boolean {
        val perms = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            listOf(
                Manifest.permission.BLUETOOTH_SCAN,
                Manifest.permission.BLUETOOTH_CONNECT,
                Manifest.permission.BLUETOOTH_ADVERTISE
            )
        } else {
            listOf(Manifest.permission.ACCESS_FINE_LOCATION)
        }
        return perms.all {
            ContextCompat.checkSelfPermission(context, it) == PackageManager.PERMISSION_GRANTED
        }
    }

    fun getNearbyPeersSnapshot(): List<Map<String, Any>> {
        val cutoff = System.currentTimeMillis() - 30_000L
        discoveredPeers.entries.removeIf { it.value.lastSeen < cutoff }
        return discoveredPeers.values.sortedByDescending { it.rssi }.map {
            mapOf(
                "deviceId" to it.address,
                "name" to it.name,
                "rssi" to it.rssi,
                "lastSeen" to it.lastSeen
            )
        }
    }

    fun start() {
        val bt = adapter ?: return
        if (!bt.isEnabled || !hasBlePermissions()) return
        startGattServer()
        startAdvertising(bt)
        startBalancedScan(bt)
    }

    fun stop() {
        val bt = adapter
        if (bt != null && hasBlePermissions()) {
            if (scanning) {
                try { bt.bluetoothLeScanner?.stopScan(scanCallback) } catch (_: Exception) {}
                scanning = false
            }
            if (advertising) {
                try { bt.bluetoothLeAdvertiser?.stopAdvertising(advertiseCallback) } catch (_: Exception) {}
                advertising = false
            }
        }
        try { gattServer?.close() } catch (_: Exception) {}
        gattServer = null
    }

    private fun startGattServer() {
        if (gattServer != null) return
        val server = bluetoothManager?.openGattServer(context, gattServerCallback) ?: return
        val service = BluetoothGattService(serviceUuid, BluetoothGattService.SERVICE_TYPE_PRIMARY)

        val transferChar = BluetoothGattCharacteristic(
            transferCharUuid,
            BluetoothGattCharacteristic.PROPERTY_WRITE or BluetoothGattCharacteristic.PROPERTY_WRITE_NO_RESPONSE,
            BluetoothGattCharacteristic.PERMISSION_WRITE
        )
        val ackChar = BluetoothGattCharacteristic(
            ackCharUuid,
            BluetoothGattCharacteristic.PROPERTY_NOTIFY or BluetoothGattCharacteristic.PROPERTY_READ,
            BluetoothGattCharacteristic.PERMISSION_READ
        )
        ackChar.addDescriptor(
            BluetoothGattDescriptor(
                UUID.fromString("00002902-0000-1000-8000-00805f9b34fb"),
                BluetoothGattDescriptor.PERMISSION_READ or BluetoothGattDescriptor.PERMISSION_WRITE
            )
        )
        service.addCharacteristic(transferChar)
        service.addCharacteristic(ackChar)
        server.addService(service)
        gattServer = server
    }

    private fun startAdvertising(bt: BluetoothAdapter) {
        if (advertising) return
        val adv = bt.bluetoothLeAdvertiser ?: return
        val settings = AdvertiseSettings.Builder()
            .setAdvertiseMode(AdvertiseSettings.ADVERTISE_MODE_BALANCED)
            .setConnectable(true)
            .setTimeout(0)
            .setTxPowerLevel(AdvertiseSettings.ADVERTISE_TX_POWER_MEDIUM)
            .build()
        val data = AdvertiseData.Builder()
            .setIncludeDeviceName(false)
            .addServiceUuid(ParcelUuid(serviceUuid))
            .build()
        adv.startAdvertising(settings, data, advertiseCallback)
        advertising = true
    }

    private fun startBalancedScan(bt: BluetoothAdapter) {
        if (scanning) return
        val scanner = bt.bluetoothLeScanner ?: return
        val filter = ScanFilter.Builder()
            .setServiceUuid(ParcelUuid(serviceUuid))
            .build()
        val settings = ScanSettings.Builder()
            .setScanMode(ScanSettings.SCAN_MODE_BALANCED)
            .build()
        scanner.startScan(listOf(filter), settings, scanCallback)
        scanning = true
    }

    private val advertiseCallback = object : AdvertiseCallback() {
        override fun onStartFailure(errorCode: Int) {
            advertising = false
        }
    }

    private val scanCallback = object : ScanCallback() {
        override fun onScanResult(callbackType: Int, result: ScanResult) {
            val device = result.device ?: return
            val addr = device.address ?: return
            val name = device.name ?: "Relay Pay Node"
            discoveredPeers[addr] = PeerInfo(addr, name, result.rssi, System.currentTimeMillis(), device)
            RelayEventBus.emit("ble_peers_updated", mapOf("count" to discoveredPeers.size))
        }
    }

    private val gattServerCallback = object : BluetoothGattServerCallback() {
        override fun onCharacteristicWriteRequest(
            device: BluetoothDevice,
            requestId: Int,
            characteristic: BluetoothGattCharacteristic,
            preparedWrite: Boolean,
            responseNeeded: Boolean,
            offset: Int,
            value: ByteArray
        ) {
            if (responseNeeded) {
                gattServer?.sendResponse(device, requestId, BluetoothGatt.GATT_SUCCESS, 0, null)
            }
            if (characteristic.uuid != transferCharUuid) return

            val reassembler = reassemblersByDevice.getOrPut(device.address) { BleFrameCodec.Reassembler() }
            when (val res = reassembler.onFrame(value)) {
                is BleFrameCodec.Reassembler.Result.PacketJson -> {
                    scope.launch {
                        val stored = handleIncomingPacketJson(res.json)
                        val ackChar = gattServer?.getService(serviceUuid)?.getCharacteristic(ackCharUuid)
                        if (ackChar != null) {
                            ackChar.value = if (stored) BleFrameCodec.ackFrame(res.txId) else BleFrameCodec.nackFrame(res.txId)
                            gattServer?.notifyCharacteristicChanged(device, ackChar, false)
                        }
                    }
                }
                is BleFrameCodec.Reassembler.Result.ReceiptJson -> {
                    scope.launch { handleIncomingReceiptJson(res.json) }
                }
                is BleFrameCodec.Reassembler.Result.Corrupted -> {
                    val ackChar = gattServer?.getService(serviceUuid)?.getCharacteristic(ackCharUuid)
                    if (ackChar != null && res.txId != null) {
                        ackChar.value = BleFrameCodec.nackFrame(res.txId)
                        gattServer?.notifyCharacteristicChanged(device, ackChar, false)
                    }
                }
                null -> Unit
            }
        }
    }

    private suspend fun handleIncomingPacketJson(jsonStr: String): Boolean {
        return try {
            val obj = JSONObject(jsonStr)
            val txId = obj.getString("txId")
            val fundingSource = obj.getString("fundingSource")
            val expiresAt = obj.getLong("expiresAt")
            val maxHops = minOf(5, obj.optInt("maxHops", 5))
            val hopCount = obj.optInt("hopCount", 0)

            // BLE accepts only OFFLINE_WALLET packets
            if (fundingSource != "OFFLINE_WALLET") return false
            if (System.currentTimeMillis() > expiresAt) return false
            if (hopCount > maxHops) return false

            val dao = RelayDatabase.getInstance(context).relayDao()
            if (dao.isSeen(txId)) return true // already seen — ACK cleanly so sender stops retrying

            dao.markSeen(SeenPacketEntity(txId, System.currentTimeMillis(), expiresAt))
            dao.insertPacketIgnore(
                PacketEntity(
                    txId = txId,
                    version = obj.optInt("version", 1),
                    keyId = obj.getString("keyId"),
                    fundingSource = fundingSource,
                    createdAt = obj.getLong("createdAt"),
                    expiresAt = expiresAt,
                    maxHops = maxHops,
                    hopCount = hopCount,
                    ciphertext = obj.getString("ciphertext"),
                    signature = obj.getString("signature"),
                    direction = "RELAYED",
                    route = "ble",
                    status = "PENDING",
                    localAmount = null,
                    localCounterparty = null,
                    localRemarks = null
                )
            )
            RelayEventBus.emit("ble_packet_received", mapOf("txId" to txId, "hopCount" to hopCount))
            true
        } catch (_: Exception) {
            false
        }
    }

    private suspend fun handleIncomingReceiptJson(receiptStr: String) {
        if (!RelayUploadWorker.verifyReceiptSignature(context, receiptStr)) return
        val obj = JSONObject(receiptStr)
        val txId = obj.getString("txId")
        val status = obj.getString("status")
        val dao = RelayDatabase.getInstance(context).relayDao()
        val pkt = dao.getPacket(txId) ?: return
        if (pkt.status == "PENDING") {
            dao.updatePacket(
                pkt.copy(
                    status = status,
                    lastError = if (obj.isNull("reasonCode")) null else obj.optString("reasonCode"),
                    receiptJson = receiptStr,
                    updatedAt = System.currentTimeMillis()
                )
            )
            RelayEventBus.emit("receipt_received", mapOf("txId" to txId, "status" to status, "via" to "ble"))
        }
    }

    suspend fun relayPendingToAllPeers() {
        if (!hasBlePermissions() || adapter?.isEnabled != true) return
        val dao = RelayDatabase.getInstance(context).relayDao()
        val now = System.currentTimeMillis()
        val pending = dao.getPendingForBleRelay(now)
        val receipts = dao.getRecentWithReceipts()

        val peers = discoveredPeers.values.filter { now - it.lastSeen < 30_000L }
        if (peers.isEmpty()) return

        for (pkt in pending) {
            val acked = ackedPeersByTx.getOrPut(pkt.txId) { ConcurrentHashMap.newKeySet() }
            val nextHop = pkt.hopCount + 1
            if (nextHop > minOf(5, pkt.maxHops)) continue

            val wireBytes = JSONObject().apply {
                put("version", pkt.version)
                put("txId", pkt.txId)
                put("keyId", pkt.keyId)
                put("fundingSource", pkt.fundingSource)
                put("createdAt", pkt.createdAt)
                put("expiresAt", pkt.expiresAt)
                put("maxHops", minOf(5, pkt.maxHops))
                put("hopCount", nextHop)
                put("ciphertext", pkt.ciphertext)
                put("signature", pkt.signature)
            }.toString().toByteArray(Charsets.UTF_8)

            val frames = BleFrameCodec.framesForPacketJson(pkt.txId, wireBytes)
            for (peer in peers) {
                if (acked.contains(peer.address)) continue
                val ok = sendFramesToPeer(peer.device, frames)
                if (ok) {
                    acked.add(peer.address)
                    RelayEventBus.emit("ble_relayed", mapOf("txId" to pkt.txId, "peer" to peer.address, "hop" to nextHop))
                }
            }
        }

        // Propagate recent signed receipts over BLE
        for (rec in receipts) {
            val rJson = rec.receiptJson ?: continue
            val frame = BleFrameCodec.frameForReceipt(rJson)
            for (peer in peers) {
                sendFramesToPeer(peer.device, listOf(frame))
            }
        }
    }

    private suspend fun sendFramesToPeer(device: BluetoothDevice, frames: List<ByteArray>): Boolean =
        withTimeoutOrNull(15_000L) {
            suspendCancellableCoroutine { cont ->
                val callback = object : BluetoothGattCallback() {
                    private var idx = 0
                    private var char: BluetoothGattCharacteristic? = null

                    override fun onConnectionStateChange(gatt: BluetoothGatt, status: Int, newState: Int) {
                        if (newState == BluetoothProfile.STATE_CONNECTED) {
                            gatt.requestMtu(517)
                        } else if (newState == BluetoothProfile.STATE_DISCONNECTED) {
                            gatt.close()
                            if (cont.isActive) cont.resume(idx >= frames.size) {}
                        }
                    }

                    override fun onMtuChanged(gatt: BluetoothGatt, mtu: Int, status: Int) {
                        gatt.discoverServices()
                    }

                    override fun onServicesDiscovered(gatt: BluetoothGatt, status: Int) {
                        val c = gatt.getService(serviceUuid)?.getCharacteristic(transferCharUuid)
                        if (c == null) {
                            gatt.disconnect()
                            if (cont.isActive) cont.resume(false) {}
                            return
                        }
                        char = c
                        writeNext(gatt)
                    }

                    override fun onCharacteristicWrite(
                        gatt: BluetoothGatt,
                        characteristic: BluetoothGattCharacteristic,
                        status: Int
                    ) {
                        if (status != BluetoothGatt.GATT_SUCCESS) {
                            gatt.disconnect()
                            if (cont.isActive) cont.resume(false) {}
                            return
                        }
                        idx++
                        writeNext(gatt)
                    }

                    private fun writeNext(gatt: BluetoothGatt) {
                        if (idx >= frames.size) {
                            gatt.disconnect()
                            if (cont.isActive) cont.resume(true) {}
                            return
                        }
                        val c = char ?: return
                        c.value = frames[idx]
                        c.writeType = BluetoothGattCharacteristic.WRITE_TYPE_DEFAULT
                        if (!gatt.writeCharacteristic(c)) {
                            gatt.disconnect()
                            if (cont.isActive) cont.resume(false) {}
                        }
                    }
                }
                val gatt = device.connectGatt(context, false, callback, BluetoothDevice.TRANSPORT_LE)
                cont.invokeOnCancellation { gatt?.close() }
            }
        } ?: false
}
