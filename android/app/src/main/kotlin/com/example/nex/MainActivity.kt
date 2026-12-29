package com.example.nex

import android.Manifest
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterFragmentActivity() {
    private var notificationsRequested = false

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "nex/companion")
        CompanionService.events = channel
        channel.setMethodCallHandler { call, result ->
            val service = Intent(this, CompanionService::class.java)
            when (call.method) {
                "off" -> stopService(service)
                "chat", "live" -> {
                    val live = call.method == "live"
                    service.putExtra("live", live)
                    try {
                        val running = CompanionService.running
                        if (running != null) running.display(live)
                        else if (Build.VERSION.SDK_INT >= 26) startForegroundService(service)
                        else startService(service)
                        if (Build.VERSION.SDK_INT >= 33 && !notificationsRequested &&
                            checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED) {
                            notificationsRequested = true
                            requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), 731)
                        }
                    } catch (e: RuntimeException) {
                        result.error("background", "Background session unavailable", null)
                        return@setMethodCallHandler
                    }
                }
                else -> {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
            }
            result.success(null)
        }
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        CompanionService.events?.setMethodCallHandler(null)
        CompanionService.events = null
        stopService(Intent(this, CompanionService::class.java))
        super.cleanUpFlutterEngine(flutterEngine)
    }
}
