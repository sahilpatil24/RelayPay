package com.yourorg.upi_mesh_app

import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.PowerManager
import android.provider.Settings
import com.yourorg.upi_mesh_app.relay.*
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel
import kotlinx.coroutines.*

class MainActivity : FlutterActivity() {

    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.Main)

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        EventChannel(flutterEngine.dartExecutor.binaryMessenger, "com.yourorg.upi_mesh_app/relay_events")
            .setStreamHandler(object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    RelayEventBus.attach(events)
                }

                override fun onCancel(arguments: Any?) {
                    RelayEventBus.attach(null)
                }
            })

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.yourorg.upi_mesh_app/relay")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "getOrCreatePublicKey" -> {
                        scope.launch(Dispatchers.IO) {
                            try {
                                val pub = KeystoreBridge.getPublicKeyBase64()
                                withContext(Dispatchers.Main) { result.success(pub) }
                            } catch (e: Exception) {
                                withContext(Dispatchers.Main) { result.error("KEYSTORE_ERR", e.message, null) }
                            }
                        }
                    }
                    "signCanonical" -> {
                        val payload = call.argument<String>("payload") ?: ""
                        scope.launch(Dispatchers.IO) {
                            try {
                                val sig = KeystoreBridge.signUtf8(payload)
                                withContext(Dispatchers.Main) { result.success(sig) }
                            } catch (e: Exception) {
                                withContext(Dispatchers.Main) { result.error("SIGN_ERR", e.message, null) }
                            }
                        }
                    }
                    "startForegroundService" -> {
                        RelayPreferences.setServiceEnabled(this, true)
                        RelayForegroundService.start(this)
                        result.success(true)
                    }
                    "stopForegroundService" -> {
                        RelayPreferences.setServiceEnabled(this, false)
                        RelayForegroundService.stop(this)
                        result.success(true)
                    }
                    "isServiceRunning" -> {
                        result.success(RelayForegroundService.isRunning)
                    }
                    "getNearbyPeers" -> {
                        val peers = RelayForegroundService.activeBleMesh?.getNearbyPeersSnapshot() ?: emptyList()
                        result.success(peers)
                    }
                    "triggerUploadAndRelay" -> {
                        scope.launch(Dispatchers.IO) {
                            RelayUploadWorker.uploadAllPending(this@MainActivity)
                            RelayForegroundService.activeBleMesh?.relayPendingToAllPeers()
                            withContext(Dispatchers.Main) { result.success(true) }
                        }
                    }
                    "savePacket" -> {
                        val args = call.arguments as Map<*, *>
                        scope.launch(Dispatchers.IO) {
                            val dao = RelayDatabase.getInstance(this@MainActivity).relayDao()
                            val txId = args["txId"] as String
                            val expiresAt = (args["expiresAt"] as Number).toLong()
                            dao.markSeen(SeenPacketEntity(txId, System.currentTimeMillis(), expiresAt))
                            val entity = PacketEntity(
                                txId = txId,
                                version = (args["version"] as Number).toInt(),
                                keyId = args["keyId"] as String,
                                fundingSource = args["fundingSource"] as String,
                                createdAt = (args["createdAt"] as Number).toLong(),
                                expiresAt = expiresAt,
                                maxHops = (args["maxHops"] as Number).toInt(),
                                hopCount = (args["hopCount"] as Number).toInt(),
                                ciphertext = args["ciphertext"] as String,
                                signature = args["signature"] as String,
                                direction = args["direction"] as String,
                                route = args["route"] as String,
                                status = args["status"] as String,
                                localAmount = (args["localAmount"] as? Number)?.toDouble(),
                                localCounterparty = args["localCounterparty"] as? String,
                                localRemarks = args["localRemarks"] as? String,
                                receiptJson = args["receiptJson"] as? String
                            )
                            dao.insertPacketIgnore(entity)
                            withContext(Dispatchers.Main) { result.success(true) }
                        }
                    }
                    "updatePacket" -> {
                        val args = call.arguments as Map<*, *>
                        val txId = args["txId"] as String
                        scope.launch(Dispatchers.IO) {
                            val dao = RelayDatabase.getInstance(this@MainActivity).relayDao()
                            val existing = dao.getPacket(txId)
                            if (existing != null) {
                                dao.updatePacket(
                                    existing.copy(
                                        route = (args["route"] as? String) ?: existing.route,
                                        status = (args["status"] as? String) ?: existing.status,
                                        lastError = args["lastError"] as? String,
                                        receiptJson = (args["receiptJson"] as? String) ?: existing.receiptJson,
                                        updatedAt = System.currentTimeMillis()
                                    )
                                )
                            }
                            withContext(Dispatchers.Main) { result.success(existing != null) }
                        }
                    }
                    "getAllPackets" -> {
                        scope.launch(Dispatchers.IO) {
                            val dao = RelayDatabase.getInstance(this@MainActivity).relayDao()
                            dao.markExpired(System.currentTimeMillis())
                            val list = dao.getAllPackets().map { p ->
                                mapOf(
                                    "txId" to p.txId,
                                    "version" to p.version,
                                    "keyId" to p.keyId,
                                    "fundingSource" to p.fundingSource,
                                    "createdAt" to p.createdAt,
                                    "expiresAt" to p.expiresAt,
                                    "maxHops" to p.maxHops,
                                    "hopCount" to p.hopCount,
                                    "ciphertext" to p.ciphertext,
                                    "signature" to p.signature,
                                    "direction" to p.direction,
                                    "route" to p.route,
                                    "status" to p.status,
                                    "localAmount" to p.localAmount,
                                    "localCounterparty" to p.localCounterparty,
                                    "localRemarks" to p.localRemarks,
                                    "lastError" to p.lastError,
                                    "receiptJson" to p.receiptJson,
                                    "updatedAt" to p.updatedAt
                                )
                            }
                            withContext(Dispatchers.Main) { result.success(list) }
                        }
                    }
                    "isCellularAvailable" -> {
                        result.success(SmsTransportBridge.isCellularAvailable(this))
                    }
                    "sendMultipartSms" -> {
                        val phone = call.argument<String>("phone") ?: ""
                        val text = call.argument<String>("text") ?: ""
                        val txId = call.argument<String>("txId") ?: ""
                        val ok = SmsTransportBridge.sendMultipartText(this, phone, text, txId)
                        result.success(ok)
                    }
                    "setConfig" -> {
                        call.argument<String>("baseUrl")?.let { RelayPreferences.setBaseUrl(this, it) }
                        call.argument<Boolean>("gatewayMode")?.let { RelayPreferences.setGatewayMode(this, it) }
                        call.argument<String>("gatewayPhone")?.let { RelayPreferences.setGatewayPhone(this, it) }
                        val rsaB64 = call.argument<String>("pinnedRsaBase64")
                        val rsaSha = call.argument<String>("pinnedRsaSha256")
                        if (rsaB64 != null && rsaSha != null) {
                            RelayPreferences.setPinnedServerKey(this, rsaB64, rsaSha)
                        }
                        if (call.argument<Boolean>("clearPinnedRsa") == true) {
                            RelayPreferences.clearPinnedServerKey(this)
                        }
                        result.success(true)
                    }
                    "getConfig" -> {
                        result.success(
                            mapOf(
                                "baseUrl" to RelayPreferences.getBaseUrl(this),
                                "nodeId" to RelayPreferences.getNodeId(this),
                                "gatewayMode" to RelayPreferences.isGatewayMode(this),
                                "gatewayPhone" to RelayPreferences.getGatewayPhone(this),
                                "pinnedRsaSha256" to RelayPreferences.getPinnedServerKeySha256(this)
                            )
                        )
                    }
                    "isIgnoringBatteryOptimizations" -> {
                        val pm = getSystemService(POWER_SERVICE) as PowerManager
                        result.success(pm.isIgnoringBatteryOptimizations(packageName))
                    }
                    "requestIgnoreBatteryOptimizations" -> {
                        val intent = Intent(Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS).apply {
                            data = Uri.parse("package:$packageName")
                        }
                        startActivity(intent)
                        result.success(true)
                    }
                    "openAppSettings" -> {
                        val intent = Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS).apply {
                            data = Uri.parse("package:$packageName")
                        }
                        startActivity(intent)
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    override fun onDestroy() {
        scope.cancel()
        super.onDestroy()
    }
}
