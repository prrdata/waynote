package com.waynote.waynote

import android.content.Context
import androidx.work.Worker
import androidx.work.WorkerParameters

class GeofenceReregisterWorker(
    appContext: Context,
    params: WorkerParameters
) : Worker(appContext, params) {
    override fun doWork(): Result {
        // Restores real persisted geofences after device reboot or app update.
        WaynoteLocationBridge(applicationContext).restorePersistedGeofences()
        return Result.success()
    }
}
