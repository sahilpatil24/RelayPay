package com.yourorg.upi_mesh_app.relay

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.net.ConnectivityManager
import android.net.Network
import android.net.NetworkCapabilities
import android.net.NetworkRequest
import android.os.Build
import android.os.IBinder
import androidx.core.app.NotificationCompat
import kotlinx.coroutines.*

class RelayForegroundService : Service() {

    companion object {
        private const val CHANNEL_ID = "relay_pay_mesh_channel"
        private const val NOTIF_ID = 1081

        @Volatile
        var isRunning: Boolean = false
            private set

        @Volatile
        var activeBleMesh: BleMeshManager? = null
            private set

        fun start(context: Context) {
            val intent = Intent(context, RelayForegroundService::class.java)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                context.startForegroundService(intent)
            } else {
                context.startService(intent)
            }
        }

        fun stop(context: Context) {
            context.stopService(Intent(context, RelayForegroundService::class.java))
        }
    }

    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.IO)
    private lateinit var bleMesh: BleMeshManager
    private var networkCallback: ConnectivityManager.NetworkCallback? = null

    override fun onCreate() {
        super.onCreate()
        isRunning = true
        createNotificationChannel()
        val notification = buildNotification()
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            startForeground(
                NOTIF_ID,
                notification,
                ServiceInfo.FOREGROUND_SERVICE_TYPE_CONNECTED_DEVICE or ServiceInfo.FOREGROUND_SERVICE_TYPE_DATA_SYNC
            )
        } else {
            startForeground(NOTIF_ID, notification)
        }

        bleMesh = BleMeshManager(this, scope)
        activeBleMesh = bleMesh
        bleMesh.start()
        registerNetworkCallback()
        startBackgroundLoop()
        RelayEventBus.emit("service_state", mapOf("running" to true))
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        bleMesh.start()
        return START_STICKY
    }

    override fun onDestroy() {
        isRunning = false
        networkCallback?.let {
            val cm = getSystemService(Context.CONNECTIVITY_SERVICE) as? ConnectivityManager
            try { cm?.unregisterNetworkCallback(it) } catch (_: Exception) {}
        }
        bleMesh.stop()
        activeBleMesh = null
        scope.cancel()
        RelayEventBus.emit("service_state", mapOf("running" to false))
        super.onDestroy()
    }

    override fun onBind(intent: Intent?): IBinder? = null

    private fun startBackgroundLoop() {
        scope.launch {
            while (isActive) {
                try {
                    val dao = RelayDatabase.getInstance(this@RelayForegroundService).relayDao()
                    val now = System.currentTimeMillis()
                    dao.markExpired(now)
                    // Cleanup seen markers older than 2 hours and settled packets older than 7 days
                    dao.pruneSeen(now - 7_200_000L)
                    dao.pruneOldPackets(now - 7L * 86_400_000L)

                    if (isOnline()) {
                        RelayUploadWorker.uploadAllPending(this@RelayForegroundService)
                    }
                    bleMesh.relayPendingToAllPeers()
                } catch (_: Exception) {
                }
                delay(10_000L)
            }
        }
    }

    private fun isOnline(): Boolean {
        val cm = getSystemService(Context.CONNECTIVITY_SERVICE) as? ConnectivityManager ?: return false
        val net = cm.activeNetwork ?: return false
        val caps = cm.getNetworkCapabilities(net) ?: return false
        return caps.hasCapability(NetworkCapabilities.NET_CAPABILITY_INTERNET)
    }

    private fun registerNetworkCallback() {
        val cm = getSystemService(Context.CONNECTIVITY_SERVICE) as? ConnectivityManager ?: return
        val cb = object : ConnectivityManager.NetworkCallback() {
            override fun onAvailable(network: Network) {
                scope.launch {
                    RelayUploadWorker.uploadAllPending(this@RelayForegroundService)
                }
            }
        }
        networkCallback = cb
        val req = NetworkRequest.Builder()
            .addCapability(NetworkCapabilities.NET_CAPABILITY_INTERNET)
            .build()
        cm.registerNetworkCallback(req, cb)
    }

    private fun createNotificationChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                CHANNEL_ID,
                "Relay Pay Mesh Service",
                NotificationManager.IMPORTANCE_LOW
            ).apply {
                description = "Keeps BLE mesh relay and auto-upload active"
            }
            val nm = getSystemService(NotificationManager::class.java)
            nm?.createNotificationChannel(channel)
        }
    }

    private fun buildNotification(): Notification {
        return NotificationCompat.Builder(this, CHANNEL_ID)
            .setContentTitle("Relay Pay Mesh Active")
            .setContentText("Listening in balanced BLE mode & auto-uploading when online")
            .setSmallIcon(android.R.drawable.stat_sys_data_bluetooth)
            .setOngoing(true)
            .build()
    }
}
