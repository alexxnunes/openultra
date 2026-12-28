package dev.openultra.open_ultra

import android.Manifest
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.location.Geocoder
import android.location.Location
import android.location.LocationManager
import android.os.Build
import android.provider.Settings
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel
import java.util.Locale

class MainActivity : FlutterActivity() {
    companion object {
        private const val METHOD_CHANNEL = "dev.openultra/native"
        private const val NOTIF_EVENT_CHANNEL = "dev.openultra/notifications"
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            METHOD_CHANNEL
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "startKeepAlive" -> {
                    val title = call.argument<String>("title") ?: "Open Ultra conectado"
                    val text = call.argument<String>("text")
                        ?: "Clima automático e alertas ativos"
                    try {
                        UltraKeepAliveService.start(applicationContext, title, text)
                        result.success(true)
                    } catch (e: Exception) {
                        result.error("KEEP_ALIVE_ERR", e.message, null)
                    }
                }

                "stopKeepAlive" -> {
                    UltraKeepAliveService.stop(applicationContext)
                    result.success(true)
                }

                "isNotificationAccessGranted" -> {
                    result.success(isNotificationListenerEnabled())
                }

                "openNotificationAccessSettings" -> {
                    val intent = Intent(Settings.ACTION_NOTIFICATION_LISTENER_SETTINGS).apply {
                        addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                    }
                    startActivity(intent)
                    result.success(true)
                }

                "getCurrentLocation" -> {
                    val loc = fetchBestLastLocation()
                    if (loc == null) {
                        result.success(null)
                    } else {
                        val city = resolveCityName(loc.latitude, loc.longitude)
                        result.success(
                            hashMapOf(
                                "lat" to loc.latitude,
                                "lon" to loc.longitude,
                                "city" to (city ?: "")
                            )
                        )
                    }
                }

                else -> result.notImplemented()
            }
        }

        EventChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            NOTIF_EVENT_CHANNEL
        ).setStreamHandler(object : EventChannel.StreamHandler {
            override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                UltraNotificationListener.eventSink = events
            }

            override fun onCancel(arguments: Any?) {
                UltraNotificationListener.eventSink = null
            }
        })
    }

    private fun isNotificationListenerEnabled(): Boolean {
        val enabled = Settings.Secure.getString(
            contentResolver,
            "enabled_notification_listeners"
        ) ?: return false
        return enabled.contains(packageName)
    }

    private fun fetchBestLastLocation(): Location? {
        val hasFine = ContextCompat.checkSelfPermission(
            this,
            Manifest.permission.ACCESS_FINE_LOCATION
        ) == PackageManager.PERMISSION_GRANTED
        val hasCoarse = ContextCompat.checkSelfPermission(
            this,
            Manifest.permission.ACCESS_COARSE_LOCATION
        ) == PackageManager.PERMISSION_GRANTED
        if (!hasFine && !hasCoarse) return null

        val lm = getSystemService(Context.LOCATION_SERVICE) as? LocationManager ?: return null
        val providers = lm.getProviders(true)
        var best: Location? = null
        for (provider in providers) {
            try {
                val loc = lm.getLastKnownLocation(provider) ?: continue
                if (best == null || loc.accuracy < best.accuracy) {
                    best = loc
                }
            } catch (_: SecurityException) {
            }
        }
        return best
    }

    @Suppress("DEPRECATION")
    private fun resolveCityName(lat: Double, lon: Double): String? {
        return try {
            val geocoder = Geocoder(this, Locale("pt", "BR"))
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                // Evita bloqueio na UI thread: usa fallback leve sincronizado em API < 33
                null
            } else {
                val list = geocoder.getFromLocation(lat, lon, 1)
                val addr = list?.firstOrNull()
                addr?.subAdminArea ?: addr?.locality ?: addr?.adminArea
            }
        } catch (_: Throwable) {
            null
        }
    }
}
