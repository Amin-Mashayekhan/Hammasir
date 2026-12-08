package dev.hammasir.hammasir

import android.Manifest
import android.content.Context
import android.content.pm.PackageManager
import android.os.BatteryManager
import android.os.Build
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * The two small things the app needs from Android that no plugin of the app covers. The Dart side is
 * `lib/platform/device_services.dart`.
 */
class MainActivity : FlutterActivity() {
    private var notificationAnswer: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "batteryPercent" -> result.success(batteryPercent())
                    "askForNotifications" -> askForNotifications(result)
                    else -> result.notImplemented()
                }
            }
    }

    /** The battery level from 0 to 100, or null when the device does not tell. */
    private fun batteryPercent(): Int? {
        val manager = getSystemService(Context.BATTERY_SERVICE) as? BatteryManager ?: return null
        val level = manager.getIntProperty(BatteryManager.BATTERY_PROPERTY_CAPACITY)
        return if (level in 0..100) level else null
    }

    /**
     * Android 13 and later show the notification of the sharing service only with this permission.
     * Answers true when notifications may be shown.
     */
    private fun askForNotifications(result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU ||
            checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) ==
            PackageManager.PERMISSION_GRANTED
        ) {
            result.success(true)
            return
        }
        if (notificationAnswer != null) {
            // The question is already on screen.
            result.success(false)
            return
        }
        notificationAnswer = result
        requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), NOTIFICATION_REQUEST)
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode != NOTIFICATION_REQUEST) return
        notificationAnswer?.success(
            grantResults.firstOrNull() == PackageManager.PERMISSION_GRANTED,
        )
        notificationAnswer = null
    }

    private companion object {
        const val CHANNEL = "hammasir/device"
        const val NOTIFICATION_REQUEST = 7411
    }
}
