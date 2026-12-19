package com.swvas.my_reminder

import android.content.ActivityNotFoundException
import android.content.Intent
import android.media.AudioAttributes
import android.media.MediaPlayer
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.provider.Settings
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import org.json.JSONObject

class MainActivity : FlutterActivity() {
    companion object {
        const val CHANNEL = "my_reminder/native"
        var active: MainActivity? = null
    }

    private var channel: MethodChannel? = null
    private var pendingAlarm: String? = null
    private var previewPlayer: MediaPlayer? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        if (savedInstanceState == null) handleIntent(intent)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        handleIntent(intent)
    }

    override fun onResume() {
        super.onResume()
        active = this
    }

    override fun onPause() {
        if (active === this) active = null
        super.onPause()
    }

    override fun onDestroy() {
        stopPreview()
        if (active === this) active = null
        super.onDestroy()
    }

    private fun handleIntent(i: Intent?) {
        if (i == null) return
        if ((i.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY) != 0) return
        val raw = i.getStringExtra(AlarmCenter.EXTRA_ALARM) ?: return
        showOverLockScreen(true)
        deliverAlarm(raw)
    }

    fun deliverAlarm(raw: String) {
        pendingAlarm = raw
        channel?.invokeMethod("alarmFired", raw)
    }

    @Suppress("DEPRECATION")
    private fun showOverLockScreen(on: Boolean) {
        if (Build.VERSION.SDK_INT >= 27) {
            setShowWhenLocked(on)
            setTurnScreenOn(on)
        } else {
            val flags = WindowManager.LayoutParams.FLAG_SHOW_WHEN_LOCKED or
                WindowManager.LayoutParams.FLAG_TURN_SCREEN_ON
            if (on) window.addFlags(flags) else window.clearFlags(flags)
        }
        if (on) {
            window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        } else {
            window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val ch = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
        channel = ch
        ch.setMethodCallHandler { call, result ->
            try {
                when (call.method) {
                    "loadData" -> result.success(
                        AlarmCenter.prefs(this).getString(AlarmCenter.KEY_DATA, null)
                    )
                    "saveData" -> {
                        AlarmCenter.prefs(this).edit()
                            .putString(AlarmCenter.KEY_DATA, call.argument<String>("data") ?: "")
                            .apply()
                        result.success(true)
                    }
                    "syncAlarms" -> {
                        AlarmCenter.syncAll(this, JSONObject(call.argument<String>("payload") ?: "{}"))
                        result.success(true)
                    }
                    "scheduleOnce" -> {
                        AlarmCenter.scheduleOne(this, JSONObject(call.argument<String>("alarm") ?: "{}"))
                        result.success(true)
                    }
                    "previewTone" -> {
                        playPreview(call.argument<String>("tone") ?: "chime")
                        result.success(true)
                    }
                    "stopPreview" -> {
                        stopPreview()
                        result.success(true)
                    }
                    "getLaunchAlarm" -> result.success(pendingAlarm)
                    "alarmClosed" -> {
                        pendingAlarm = null
                        showOverLockScreen(false)
                        result.success(true)
                    }
                    "stopAlarm" -> {
                        AlarmCenter.stopRinging(this, call.argument<Int>("id") ?: 0)
                        result.success(true)
                    }
                    "snoozeAlarm" -> {
                        AlarmCenter.snooze(
                            this,
                            JSONObject(call.argument<String>("alarm") ?: "{}"),
                            call.argument<Int>("minutes") ?: 5
                        )
                        result.success(true)
                    }
                    "permissionStatus" -> result.success(AlarmCenter.permissionStatus(this).toString())
                    "requestNotifications" -> {
                        if (Build.VERSION.SDK_INT >= 33) {
                            requestPermissions(arrayOf("android.permission.POST_NOTIFICATIONS"), 4101)
                        }
                        result.success(true)
                    }
                    "openSettings" -> {
                        openSettings(call.argument<String>("kind") ?: "app")
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            } catch (e: Exception) {
                result.error("native_error", e.message, null)
            }
        }
    }

    private fun playPreview(tone: String) {
        stopPreview()
        val player = MediaPlayer()
        player.setAudioAttributes(
            AudioAttributes.Builder()
                .setUsage(AudioAttributes.USAGE_ALARM)
                .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                .build()
        )
        player.setDataSource(this, AlarmCenter.toneUri(this, tone))
        player.setOnCompletionListener { stopPreview() }
        player.prepare()
        player.start()
        previewPlayer = player
    }

    private fun stopPreview() {
        val p = previewPlayer ?: return
        previewPlayer = null
        try {
            if (p.isPlaying) p.stop()
        } catch (e: Exception) {
            android.util.Log.w("MyReminder", "Preview stop failed", e)
        }
        p.release()
    }

    private fun appDetails(): Intent =
        Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:$packageName"))

    private fun openSettings(kind: String) {
        val intent: Intent = when (kind) {
            "notifications" ->
                if (Build.VERSION.SDK_INT >= 26) {
                    Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS)
                        .putExtra(Settings.EXTRA_APP_PACKAGE, packageName)
                } else appDetails()
            "exact" ->
                if (Build.VERSION.SDK_INT >= 31) {
                    Intent("android.settings.REQUEST_SCHEDULE_EXACT_ALARM", Uri.parse("package:$packageName"))
                } else appDetails()
            "fullscreen" ->
                if (Build.VERSION.SDK_INT >= 34) {
                    Intent("android.settings.MANAGE_APP_USE_FULL_SCREEN_INTENT", Uri.parse("package:$packageName"))
                } else appDetails()
            "battery" ->
                if (Build.VERSION.SDK_INT >= 23) {
                    Intent(
                        "android.settings.REQUEST_IGNORE_BATTERY_OPTIMIZATIONS",
                        Uri.parse("package:$packageName")
                    )
                } else appDetails()
            else -> appDetails()
        }
        try {
            startActivity(intent)
        } catch (e: ActivityNotFoundException) {
            startActivity(appDetails())
        } catch (e: SecurityException) {
            startActivity(appDetails())
        }
    }
}
