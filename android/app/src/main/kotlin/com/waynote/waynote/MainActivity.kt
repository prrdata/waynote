package com.waynote.waynote

import android.Manifest
import android.os.Build
import androidx.core.app.ActivityCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val channelName = "com.waynote.app/location"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val bridge = WaynoteLocationBridge(applicationContext)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "getHealth" -> result.success(bridge.healthSnapshot())
                    "syncGeofences" -> {
                        @Suppress("UNCHECKED_CAST")
                        val fences = call.argument<List<Map<String, Any>>>("fences") ?: emptyList()
                        bridge.syncGeofences(fences)
                        result.success(true)
                    }
                    "updateWidget" -> {
                        bridge.updateWidgetSnapshot(
                            areaName = call.argument<String>("areaName") ?: "Waynote",
                            subtitle = call.argument<String>("subtitle") ?: "",
                            accentHex = call.argument<String>("accentHex") ?: "#C26D4A",
                            offline = call.argument<Boolean>("offline") ?: false
                        )
                        result.success(true)
                    }
                    "requestWhileUsing" -> {
                        ActivityCompat.requestPermissions(
                            this,
                            arrayOf(
                                Manifest.permission.ACCESS_COARSE_LOCATION,
                                Manifest.permission.ACCESS_FINE_LOCATION
                            ),
                            4101
                        )
                        result.success(true)
                    }
                    "requestAlways" -> {
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                            ActivityCompat.requestPermissions(
                                this,
                                arrayOf(Manifest.permission.ACCESS_BACKGROUND_LOCATION),
                                4102
                            )
                        }
                        result.success(true)
                    }
                    "requestNotificationPermission" -> {
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                            ActivityCompat.requestPermissions(
                                this,
                                arrayOf(Manifest.permission.POST_NOTIFICATIONS),
                                4103
                            )
                        }
                        result.success(true)
                    }
                    "showNotification" -> {
                        bridge.showLocalNotification(
                            title = call.argument<String>("title") ?: "Waynote",
                            body = call.argument<String>("body") ?: ""
                        )
                        result.success(true)
                    }
                    "loadState" -> result.success(bridge.loadStateJson())
                    "saveState" -> {
                        bridge.saveStateJson(call.argument<String>("json") ?: "{}")
                        result.success(true)
                    }
                    "clearState" -> {
                        bridge.clearStateJson()
                        result.success(true)
                    }
                    "openSettings" -> {
                        bridge.openAppSettings()
                        result.success(true)
                    }
                    "getCurrentLocation" -> {
                        bridge.getCurrentLocationOnce { loc -> result.success(loc) }
                    }
                    "consumeMissedAreas" -> {
                        result.success(bridge.consumeMissedAreaIds())
                    }
                    else -> result.notImplemented()
                }
            }
    }
}
