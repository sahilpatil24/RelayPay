package com.yourorg.upi_mesh_app.relay

import android.os.Handler
import android.os.Looper
import io.flutter.plugin.common.EventChannel

object RelayEventBus {
    private val mainHandler = Handler(Looper.getMainLooper())
    @Volatile
    private var sink: EventChannel.EventSink? = null

    fun attach(eventSink: EventChannel.EventSink?) {
        sink = eventSink
    }

    fun emit(type: String, payload: Map<String, Any?> = emptyMap()) {
        val current = sink ?: return
        val event = HashMap<String, Any?>(payload).apply {
            put("type", type)
            put("timestamp", System.currentTimeMillis())
        }
        mainHandler.post {
            try {
                current.success(event)
            } catch (_: Exception) {
            }
        }
    }
}
