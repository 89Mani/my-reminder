package com.swvas.my_reminder

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import org.json.JSONObject

class AlarmReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        try {
            when (intent.action) {
                AlarmCenter.ACTION_FIRE -> {
                    val raw = intent.getStringExtra(AlarmCenter.EXTRA_ALARM) ?: return
                    val alarm = JSONObject(raw)
                    AlarmCenter.ring(context, alarm)
                    AlarmCenter.afterFired(context, alarm)
                    // If the app is open on screen, show the pop-up right away.
                    MainActivity.active?.deliverAlarm(raw)
                }
                AlarmCenter.ACTION_STOP -> {
                    AlarmCenter.stopRinging(context, intent.getIntExtra("id", 0))
                }
                AlarmCenter.ACTION_SNOOZE -> {
                    val raw = intent.getStringExtra(AlarmCenter.EXTRA_ALARM) ?: return
                    AlarmCenter.snooze(context, JSONObject(raw), AlarmCenter.snoozeMinutes(context))
                }
            }
        } catch (e: Exception) {
            android.util.Log.e("MyReminder", "Alarm receiver failed", e)
        }
    }
}
