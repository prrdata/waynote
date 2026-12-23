package com.waynote.waynote

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import com.google.android.gms.location.Geofence
import com.google.android.gms.location.GeofencingEvent

class GeofenceBroadcastReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val event = GeofencingEvent.fromIntent(intent) ?: return
        if (event.hasError()) return
        val transition = event.geofenceTransition
        if (transition != Geofence.GEOFENCE_TRANSITION_ENTER) return

        val firstId = event.triggeringGeofences?.firstOrNull()?.requestId ?: return
        val prefs = context.getSharedPreferences(WaynoteLocationBridge.PREFS, Context.MODE_PRIVATE)
        val missed = prefs.getStringSet(WaynoteLocationBridge.MISSED_AREAS_KEY, emptySet())?.toMutableSet() ?: mutableSetOf()
        if (firstId != "__waynote_refresh_ring__") {
            missed.add(firstId)
        }
        prefs.edit()
            .putString("lastTriggeredAreaId", firstId)
            .putLong("lastTriggeredAtMs", System.currentTimeMillis())
            .putStringSet(WaynoteLocationBridge.MISSED_AREAS_KEY, missed)
            .apply()
    }
}
