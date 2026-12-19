package com.swvas.my_reminder

import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.media.AudioAttributes
import android.net.Uri
import android.os.Build
import android.os.PowerManager
import org.json.JSONArray
import org.json.JSONObject
import java.text.SimpleDateFormat
import java.util.Calendar
import java.util.Date
import java.util.Locale

/**
 * Native alarm engine: schedules exact alarms, rings them with a looping
 * high-priority notification (heads-up pop-up, full screen on the lock screen),
 * handles Stop / Snooze and repeats.
 */
object AlarmCenter {
    const val PREFS = "my_reminder_native"
    const val KEY_DATA = "app_data"
    const val KEY_ALARMS = "alarms"
    const val KEY_SNOOZE = "snooze_minutes"

    const val ACTION_FIRE = "com.swvas.my_reminder.FIRE"
    const val ACTION_STOP = "com.swvas.my_reminder.STOP"
    const val ACTION_SNOOZE = "com.swvas.my_reminder.SNOOZE"
    const val EXTRA_ALARM = "alarm"

    private const val SNOOZE_OFFSET = 500000
    private const val CHANNEL_PREFIX = "reminder_alarm_v1_"

    fun toneRes(tone: String): Int = when (tone) {
        "classic" -> R.raw.classic
        "digital" -> R.raw.digital
        "bell" -> R.raw.bell
        "rise" -> R.raw.rise
        "gentle" -> R.raw.gentle
        else -> R.raw.chime
    }

    private fun toneKey(tone: String): String =
        if (tone in listOf("chime", "classic", "digital", "bell", "rise", "gentle")) tone else "chime"

    private fun toneLabel(tone: String): String = when (tone) {
        "classic" -> "Classic Beep"
        "digital" -> "Digital"
        "bell" -> "Temple Bell"
        "rise" -> "Rising"
        "gentle" -> "Gentle Marimba"
        else -> "Chime"
    }

    fun prefs(ctx: Context): SharedPreferences =
        ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    private fun immutable(flags: Int): Int =
        if (Build.VERSION.SDK_INT >= 23) flags or PendingIntent.FLAG_IMMUTABLE else flags

    private fun dayKey(time: Long): String =
        SimpleDateFormat("yyyy-MM-dd", Locale.US).format(Date(time))

    // ---------------- Scheduling ----------------

    /** Replaces all scheduled alarms with the list sent from the app. */
    fun syncAll(ctx: Context, payload: JSONObject) {
        val p = prefs(ctx)
        val old = JSONArray(p.getString(KEY_ALARMS, "[]") ?: "[]")
        for (i in 0 until old.length()) {
            cancelScheduled(ctx, old.getJSONObject(i).optInt("id"))
        }
        val alarms = payload.optJSONArray("alarms") ?: JSONArray()
        for (i in 0 until alarms.length()) {
            scheduleOne(ctx, alarms.getJSONObject(i))
        }
        p.edit()
            .putString(KEY_ALARMS, alarms.toString())
            .putInt(KEY_SNOOZE, payload.optInt("snooze", 5))
            .apply()
    }

    fun scheduleOne(ctx: Context, a: JSONObject) {
        val id = a.getInt("id")
        val time = a.getLong("time")
        val am = ctx.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val fire = Intent(ctx, AlarmReceiver::class.java)
            .setAction(ACTION_FIRE)
            .putExtra(EXTRA_ALARM, a.toString())
        val firePi = PendingIntent.getBroadcast(
            ctx, id, fire, immutable(PendingIntent.FLAG_UPDATE_CURRENT)
        )
        val show = Intent(ctx, MainActivity::class.java)
        val showPi = PendingIntent.getActivity(
            ctx, id, show, immutable(PendingIntent.FLAG_UPDATE_CURRENT)
        )
        try {
            am.setAlarmClock(AlarmManager.AlarmClockInfo(time, showPi), firePi)
        } catch (e: SecurityException) {
            if (Build.VERSION.SDK_INT >= 23) {
                am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, time, firePi)
            } else {
                am.set(AlarmManager.RTC_WAKEUP, time, firePi)
            }
        }
    }

    private fun cancelScheduled(ctx: Context, id: Int) {
        val am = ctx.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val fire = Intent(ctx, AlarmReceiver::class.java).setAction(ACTION_FIRE)
        val pi = PendingIntent.getBroadcast(
            ctx, id, fire, immutable(PendingIntent.FLAG_NO_CREATE)
        )
        if (pi != null) {
            am.cancel(pi)
            pi.cancel()
        }
    }

    /** After a repeating alarm rings, schedule its next time. */
    fun afterFired(ctx: Context, a: JSONObject) {
        if (a.optBoolean("snooze", false)) return
        val step = when (a.optString("repeat", "none")) {
            "daily" -> 1
            "weekly" -> 7
            else -> 0
        }
        val p = prefs(ctx)
        val stored = JSONArray(p.getString(KEY_ALARMS, "[]") ?: "[]")
        val updated = JSONArray()
        for (i in 0 until stored.length()) {
            val s = stored.getJSONObject(i)
            if (s.optInt("id") != a.getInt("id")) updated.put(s)
        }
        if (step > 0) {
            val next = JSONObject(a.toString())
            val cal = Calendar.getInstance()
            cal.timeInMillis = a.getLong("time")
            val now = System.currentTimeMillis()
            while (cal.timeInMillis <= now) cal.add(Calendar.DAY_OF_YEAR, step)
            next.put("time", cal.timeInMillis)
            next.put("day", dayKey(cal.timeInMillis))
            scheduleOne(ctx, next)
            updated.put(next)
        }
        p.edit().putString(KEY_ALARMS, updated.toString()).apply()
    }

    /** Reschedules saved alarms after the phone restarts. */
    fun restoreAll(ctx: Context) {
        val p = prefs(ctx)
        val stored = JSONArray(p.getString(KEY_ALARMS, "[]") ?: "[]")
        val now = System.currentTimeMillis()
        val kept = JSONArray()
        for (i in 0 until stored.length()) {
            val a = stored.getJSONObject(i)
            var time = a.optLong("time")
            val step = when (a.optString("repeat", "none")) {
                "daily" -> 1
                "weekly" -> 7
                else -> 0
            }
            if (time <= now) {
                if (step == 0) continue
                val cal = Calendar.getInstance()
                cal.timeInMillis = time
                while (cal.timeInMillis <= now) cal.add(Calendar.DAY_OF_YEAR, step)
                time = cal.timeInMillis
                a.put("time", time)
                a.put("day", dayKey(time))
            }
            scheduleOne(ctx, a)
            kept.put(a)
        }
        p.edit().putString(KEY_ALARMS, kept.toString()).apply()
    }

    fun snooze(ctx: Context, a: JSONObject, minutes: Int) {
        stopRinging(ctx, a.optInt("id"))
        val s = JSONObject(a.toString())
        val taskId = a.optInt("taskId", a.optInt("id"))
        val snoozeId = if (taskId >= 0) SNOOZE_OFFSET + taskId else SNOOZE_OFFSET - 1
        s.put("id", snoozeId)
        s.put("snooze", true)
        s.put("repeat", "none")
        s.put("time", System.currentTimeMillis() + minutes * 60_000L)
        scheduleOne(ctx, s)
    }

    fun snoozeMinutes(ctx: Context): Int = prefs(ctx).getInt(KEY_SNOOZE, 5)

    // ---------------- Ringing ----------------

    private fun ensureChannel(ctx: Context, tone: String): String {
        val id = CHANNEL_PREFIX + tone
        if (Build.VERSION.SDK_INT >= 26) {
            val nm = ctx.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            if (nm.getNotificationChannel(id) == null) {
                val ch = NotificationChannel(id, "Alarm · " + toneLabel(tone), NotificationManager.IMPORTANCE_HIGH)
                ch.description = "Reminder alarms that ring with the " + toneLabel(tone) + " tone"
                ch.setSound(
                    toneUri(ctx, tone),
                    AudioAttributes.Builder()
                        .setUsage(AudioAttributes.USAGE_ALARM)
                        .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                        .build()
                )
                ch.enableVibration(true)
                ch.vibrationPattern = longArrayOf(0, 700, 500, 700)
                ch.lockscreenVisibility = Notification.VISIBILITY_PUBLIC
                ch.setBypassDnd(true)
                nm.createNotificationChannel(ch)
            }
        }
        return id
    }

    fun toneUri(ctx: Context, tone: String): Uri =
        Uri.parse("android.resource://" + ctx.packageName + "/" + toneRes(tone))

    @Suppress("DEPRECATION")
    fun ring(ctx: Context, a: JSONObject) {
        val nm = ctx.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        val id = a.getInt("id")
        val tone = toneKey(a.optString("tone", "chime"))
        val channelId = ensureChannel(ctx, tone)
        val title = a.optString("title", "Reminder").ifEmpty { "Reminder" }
        val body = a.optString("body", "").ifEmpty { "It's time for your work." }

        val open = Intent(ctx, MainActivity::class.java)
            .setAction("com.swvas.my_reminder.OPEN_ALARM_$id")
            .putExtra(EXTRA_ALARM, a.toString())
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
        val openPi = PendingIntent.getActivity(ctx, id, open, immutable(PendingIntent.FLAG_UPDATE_CURRENT))

        val stop = Intent(ctx, AlarmReceiver::class.java).setAction(ACTION_STOP).putExtra("id", id)
        val stopPi = PendingIntent.getBroadcast(ctx, id, stop, immutable(PendingIntent.FLAG_UPDATE_CURRENT))

        val snooze = Intent(ctx, AlarmReceiver::class.java)
            .setAction(ACTION_SNOOZE)
            .putExtra(EXTRA_ALARM, a.toString())
        val snoozePi = PendingIntent.getBroadcast(ctx, id, snooze, immutable(PendingIntent.FLAG_UPDATE_CURRENT))

        val b: Notification.Builder =
            if (Build.VERSION.SDK_INT >= 26) Notification.Builder(ctx, channelId) else Notification.Builder(ctx)
        b.setSmallIcon(android.R.drawable.ic_lock_idle_alarm)
            .setContentTitle(title)
            .setContentText(body)
            .setStyle(Notification.BigTextStyle().bigText(body))
            .setCategory(Notification.CATEGORY_ALARM)
            .setVisibility(Notification.VISIBILITY_PUBLIC)
            .setContentIntent(openPi)
            .setFullScreenIntent(openPi, true)
            .setAutoCancel(true)
            .setOngoing(true)
            .setShowWhen(true)
            .setWhen(System.currentTimeMillis())
            .addAction(Notification.Action.Builder(android.R.drawable.ic_menu_close_clear_cancel, "Stop", stopPi).build())
            .addAction(
                Notification.Action.Builder(
                    android.R.drawable.ic_popup_reminder,
                    "Snooze " + snoozeMinutes(ctx) + " min",
                    snoozePi
                ).build()
            )
        if (Build.VERSION.SDK_INT >= 26) {
            b.setTimeoutAfter(10 * 60 * 1000L)
        } else {
            b.setPriority(Notification.PRIORITY_MAX)
            b.setSound(
                toneUri(ctx, tone),
                AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_ALARM)
                    .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                    .build()
            )
            b.setVibrate(longArrayOf(0, 700, 500, 700))
        }
        val n = b.build()
        n.flags = n.flags or Notification.FLAG_INSISTENT
        nm.notify(id, n)
    }

    fun stopRinging(ctx: Context, id: Int) {
        val nm = ctx.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        nm.cancel(id)
    }

    // ---------------- Permissions ----------------

    fun permissionStatus(ctx: Context): JSONObject {
        val nm = ctx.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        val am = ctx.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val pm = ctx.getSystemService(Context.POWER_SERVICE) as PowerManager
        val o = JSONObject()
        o.put("notifications", if (Build.VERSION.SDK_INT >= 24) nm.areNotificationsEnabled() else true)
        o.put("exactAlarm", if (Build.VERSION.SDK_INT >= 31) am.canScheduleExactAlarms() else true)
        o.put("fullScreen", if (Build.VERSION.SDK_INT >= 34) nm.canUseFullScreenIntent() else true)
        o.put(
            "battery",
            if (Build.VERSION.SDK_INT >= 23) pm.isIgnoringBatteryOptimizations(ctx.packageName) else true
        )
        return o
    }
}
