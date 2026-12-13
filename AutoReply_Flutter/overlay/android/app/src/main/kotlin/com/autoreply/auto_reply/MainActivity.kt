package com.autoreply.auto_reply

import android.content.ComponentName
import android.content.Intent
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "auto_reply/native")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "getConfig" -> result.success(Store.getConfig(this))
                    "saveConfig" -> {
                        Store.saveConfig(this, call.arguments as? String ?: "{}")
                        result.success(null)
                    }
                    "getLog" -> result.success(Store.getLog(this))
                    "clearLog" -> {
                        Store.clearLog(this)
                        result.success(null)
                    }
                    "hasPermission" -> result.success(hasNotificationAccess())
                    "openPermissionSettings" -> {
                        val intent = Intent("android.settings.ACTION_NOTIFICATION_LISTENER_SETTINGS")
                            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                        startActivity(intent)
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun hasNotificationAccess(): Boolean {
        val flat = Settings.Secure.getString(contentResolver, "enabled_notification_listeners") ?: return false
        return flat.split(":").any { ComponentName.unflattenFromString(it)?.packageName == packageName }
    }
}
