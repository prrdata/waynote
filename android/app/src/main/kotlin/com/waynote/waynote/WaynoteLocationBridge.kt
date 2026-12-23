package com.waynote.waynote

import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.PowerManager
import android.provider.Settings
import androidx.core.app.NotificationCompat
import androidx.core.content.ContextCompat
import com.google.android.gms.location.Geofence
import com.google.android.gms.location.GeofencingRequest
import com.google.android.gms.location.LocationServices

class WaynoteLocationBridge(private val context: Context) {
    private val geofencingClient = LocationServices.getGeofencingClient(context)
    private var activeCount: Int = 0

    companion object {
        const val HARD_LIMIT = 100
        const val PREFS = "waynote_widget_prefs"
        const val STATE_KEY = "waynote_persisted_state_v1"
        const val SAVED_FENCES_KEY = "waynote_saved_fences_json"
        const val MISSED_AREAS_KEY = "waynote_missed_area_ids"
        const val CHANNEL_ID = "waynote_quiet_arrivals"
    }

    private fun ensureChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val mgr = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            val existing = mgr.getNotificationChannel(CHANNEL_ID)
            if (existing == null) {
                val ch = NotificationChannel(
                    CHANNEL_ID,
                    "Quiet Area Arrivals",
                    NotificationManager.IMPORTANCE_DEFAULT
                ).apply {
                    description = "Rare, offline-generated arrival notes when you enter a new country, city, or district."
                }
                mgr.createNotificationChannel(ch)
            }
        }
    }

    private fun pendingIntent(): PendingIntent {
        val intent = Intent(context, GeofenceBroadcastReceiver::class.java)
        val flags = PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_MUTABLE
        return PendingIntent.getBroadcast(context, 4201, intent, flags)
    }

    fun syncGeofences(fences: List<Map<String, Any>>) {
        // Persist fences locally so BOOT_COMPLETED & MY_PACKAGE_REPLACED restore real regions.
        val arr = org.json.JSONArray()
        for (m in fences.take(HARD_LIMIT)) {
            val obj = org.json.JSONObject()
            for ((k, v) in m) obj.put(k, v)
            arr.put(obj)
        }
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit()
            .putString(SAVED_FENCES_KEY, arr.toString())
            .apply()

        if (!hasFineLocation()) return
        val capped = fences.take(HARD_LIMIT).mapNotNull { m ->
            val id = m["id"] as? String ?: return@mapNotNull null
            val lat = (m["lat"] as? Number)?.toDouble() ?: return@mapNotNull null
            val lng = (m["lng"] as? Number)?.toDouble() ?: return@mapNotNull null
            val radius = ((m["radiusM"] as? Number)?.toFloat() ?: 500f).coerceAtLeast(100f)
            Geofence.Builder()
                .setRequestId(id)
                .setCircularRegion(lat, lng, radius)
                .setExpirationDuration(Geofence.NEVER_EXPIRE)
                .setTransitionTypes(Geofence.GEOFENCE_TRANSITION_ENTER or Geofence.GEOFENCE_TRANSITION_EXIT)
                .setLoiteringDelay(5 * 60 * 1000)
                .build()
        }
        val pi = pendingIntent()
        geofencingClient.removeGeofences(pi).addOnCompleteListener {
            if (capped.isEmpty()) {
                activeCount = 0
                return@addOnCompleteListener
            }
            val request = GeofencingRequest.Builder()
                .setInitialTrigger(GeofencingRequest.INITIAL_TRIGGER_ENTER)
                .addGeofences(capped)
                .build()
            try {
                geofencingClient.addGeofences(request, pi)
                    .addOnSuccessListener { activeCount = capped.size }
            } catch (_: SecurityException) {
                activeCount = 0
            }
        }
    }

    fun restorePersistedGeofences() {
        val raw = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).getString(SAVED_FENCES_KEY, null)
            ?: return
        try {
            val arr = org.json.JSONArray(raw)
            val list = mutableListOf<Map<String, Any>>()
            for (i in 0 until arr.length()) {
                val obj = arr.getJSONObject(i)
                list.add(
                    mapOf(
                        "id" to obj.optString("id"),
                        "lat" to obj.optDouble("lat"),
                        "lng" to obj.optDouble("lng"),
                        "radiusM" to obj.optDouble("radiusM", 500.0)
                    )
                )
            }
            syncGeofences(list)
        } catch (_: Exception) {
            // Corrupted cache ignored safely; next app open refreshes fences.
        }
    }

    fun consumeMissedAreaIds(): List<String> {
        val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        val set = prefs.getStringSet(MISSED_AREAS_KEY, emptySet())?.toList() ?: emptyList()
        prefs.edit().remove(MISSED_AREAS_KEY).apply()
        return set
    }

    fun showLocalNotification(title: String, body: String) {
        ensureChannel()
        val mgr = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        val notif = NotificationCompat.Builder(context, CHANNEL_ID)
            .setSmallIcon(android.R.drawable.ic_dialog_map)
            .setContentTitle(title)
            .setContentText(body)
            .setStyle(NotificationCompat.BigTextStyle().bigText(body))
            .setAutoCancel(true)
            .build()
        mgr.notify((System.currentTimeMillis() and 0x7fffffff).toInt(), notif)
    }

    fun loadStateJson(): String? =
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).getString(STATE_KEY, null)

    fun saveStateJson(json: String) {
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit()
            .putString(STATE_KEY, json)
            .apply()
    }

    fun clearStateJson() {
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit().clear().apply()
        WaynoteWidgetProvider.refreshAll(context)
    }

    fun openAppSettings() {
        val intent = Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS).apply {
            data = Uri.fromParts("package", context.packageName, null)
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        }
        context.startActivity(intent)
    }

    /** Single low-power location lookup (never continuous GPS). */
    fun getCurrentLocationOnce(onResult: (Map<String, Any>?) -> Unit) {
        if (!hasFineLocation() && ContextCompat.checkSelfPermission(
                context,
                android.Manifest.permission.ACCESS_COARSE_LOCATION
            ) != PackageManager.PERMISSION_GRANTED
        ) {
            onResult(null)
            return
        }
        val fused = LocationServices.getFusedLocationProviderClient(context)
        try {
            fused.lastLocation
                .addOnSuccessListener { loc ->
                    if (loc != null) {
                        onResult(
                            mapOf(
                                "lat" to loc.latitude,
                                "lng" to loc.longitude,
                                "accuracyM" to loc.accuracy.toDouble()
                            )
                        )
                    } else {
                        onResult(null)
                    }
                }
                .addOnFailureListener { onResult(null) }
        } catch (_: SecurityException) {
            onResult(null)
        }
    }

    fun healthSnapshot(): Map<String, Any> {
        val hasFine = hasFineLocation()
        val hasBg = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            ContextCompat.checkSelfPermission(
                context,
                android.Manifest.permission.ACCESS_BACKGROUND_LOCATION
            ) == PackageManager.PERMISSION_GRANTED
        } else {
            hasFine
        }
        val perm = when {
            hasFine && hasBg -> "always"
            hasFine -> "whileUsing"
            else -> "denied"
        }
        val pm = context.getSystemService(Context.POWER_SERVICE) as PowerManager
        val ignoringOpt = pm.isIgnoringBatteryOptimizations(context.packageName)
        val isSamsung = Build.MANUFACTURER.equals("samsung", ignoreCase = true)

        return mapOf(
            "platform" to "Android",
            "permission" to perm,
            "preciseLocation" to hasFine,
            "lowPowerMode" to pm.isPowerSaveMode,
            "batteryOptimizationIgnored" to ignoringOpt,
            "samsungDeepSleepDetected" to (isSamsung && !ignoringOpt),
            "activeGeofenceCount" to activeCount,
            "osGeofenceLimit" to HARD_LIMIT
        )
    }

    fun updateWidgetSnapshot(areaName: String, subtitle: String, accentHex: String, offline: Boolean) {
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit()
            .putString("areaName", areaName)
            .putString("subtitle", subtitle)
            .putString("accentHex", accentHex)
            .putBoolean("offline", offline)
            .apply()
        WaynoteWidgetProvider.refreshAll(context)
    }

    private fun hasFineLocation(): Boolean =
        ContextCompat.checkSelfPermission(
            context,
            android.Manifest.permission.ACCESS_FINE_LOCATION
        ) == PackageManager.PERMISSION_GRANTED
}
