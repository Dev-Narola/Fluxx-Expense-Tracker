package com.flux.finance.flux

import android.os.Build
import android.os.Bundle
import android.view.WindowManager
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterFragmentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // Finance app: keep balances and PIN entry out of screenshots and the recents thumbnail.
        window.setFlags(WindowManager.LayoutParams.FLAG_SECURE, WindowManager.LayoutParams.FLAG_SECURE)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "flux/security")
            .setMethodCallHandler { call, result ->
                if (call.method == "isRooted") result.success(isRooted()) else result.notImplemented()
            }
    }

    // Rooted-phone check (S1): a test-signed system image, or an su binary / root manager on disk.
    // shortcut: root that hides itself (e.g. Magisk DenyList) passes; use Play Integrity if that matters.
    private fun isRooted(): Boolean {
        if (Build.TAGS?.contains("test-keys") == true) return true
        return listOf(
            "/system/bin/su", "/system/xbin/su", "/sbin/su", "/su/bin/su",
            "/system/sd/xbin/su", "/system/bin/failsafe/su",
            "/data/local/su", "/data/local/bin/su", "/data/local/xbin/su",
            "/system/app/Superuser.apk", "/data/adb/magisk",
        ).any { File(it).exists() }
    }
}
