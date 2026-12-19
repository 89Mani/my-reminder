package com.swvas.my_reminder

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

/** Puts the alarms back after the phone restarts or the app is updated. */
class BootReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        try {
            AlarmCenter.restoreAll(context)
        } catch (e: Exception) {
            android.util.Log.e("MyReminder", "Restoring alarms failed", e)
        }
    }
}
