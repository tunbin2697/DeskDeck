package com.deskdeck.deskdeck_mobile

import android.content.Context
import android.database.ContentObserver
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity(), SensorEventListener {
    private val wakelockChannel = "deskdeck/wakelock"
    private val deviceChannel = "deskdeck/device"
    private val proximityChannel = "deskdeck/proximity"
    private val brightnessChannel = "deskdeck/brightness"

    private var sensorManager: SensorManager? = null
    private var proximitySensor: Sensor? = null
    private var proximitySink: EventChannel.EventSink? = null
    private var brightnessSink: EventChannel.EventSink? = null
    private var brightnessObserver: ContentObserver? = null
    private var lastNear: Boolean? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        sensorManager = getSystemService(Context.SENSOR_SERVICE) as? SensorManager
        proximitySensor = sensorManager?.getDefaultSensor(Sensor.TYPE_PROXIMITY)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, wakelockChannel)
            .setMethodCallHandler { call, result ->
                if (call.method == "setEnabled") {
                    setWakelock(call.argument<Boolean>("enabled") ?: false)
                    result.success(null)
                } else {
                    result.notImplemented()
                }
            }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, deviceChannel)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "setWakelock" -> {
                        setWakelock(call.argument<Boolean>("enabled") ?: false)
                        result.success(null)
                    }
                    "setBrightness" -> {
                        val value = call.argument<Double>("value") ?: -1.0
                        applyBrightness(value)
                        result.success(null)
                    }
                    "getSystemBrightness" -> {
                        result.success(readSystemBrightnessMap())
                    }
                    "hasProximitySensor" -> {
                        result.success(proximitySensor != null)
                    }
                    "getDeviceName" -> {
                        val brand = android.os.Build.MANUFACTURER.orEmpty().trim()
                        val model = android.os.Build.MODEL.orEmpty().trim()
                        val label = if (model.lowercase().startsWith(brand.lowercase())) {
                            model
                        } else {
                            "$brand $model".trim()
                        }
                        result.success(label.ifEmpty { "DeskDeck Android" })
                    }
                    else -> result.notImplemented()
                }
            }

        EventChannel(flutterEngine.dartExecutor.binaryMessenger, proximityChannel)
            .setStreamHandler(object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    proximitySink = events
                    lastNear = null
                    registerProximity()
                }

                override fun onCancel(arguments: Any?) {
                    proximitySink = null
                    unregisterProximity()
                }
            })

        EventChannel(flutterEngine.dartExecutor.binaryMessenger, brightnessChannel)
            .setStreamHandler(object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    brightnessSink = events
                    registerBrightnessObserver()
                    readSystemBrightnessMap()?.let { events?.success(it) }
                }

                override fun onCancel(arguments: Any?) {
                    brightnessSink = null
                    unregisterBrightnessObserver()
                }
            })
    }

    private fun getMaxBrightness(): Int {
        val maxResId = resources.getIdentifier(
            "config_screenBrightnessSettingMaximum",
            "integer",
            "android"
        )
        val resMax = if (maxResId > 0) {
            resources.getInteger(maxResId).coerceAtLeast(255)
        } else {
            255
        }
        val raw = try {
            Settings.System.getInt(contentResolver, Settings.System.SCREEN_BRIGHTNESS, 128)
        } catch (_: Exception) {
            128
        }
        return if (raw > resMax) 4095 else resMax
    }

    private fun applyBrightness(value: Double) {
        val canWrite = android.os.Build.VERSION.SDK_INT < android.os.Build.VERSION_CODES.M ||
            Settings.System.canWrite(this)
        if (canWrite) {
            try {
                if (value < 0.0) {
                    Settings.System.putInt(
                        contentResolver,
                        Settings.System.SCREEN_BRIGHTNESS_MODE,
                        Settings.System.SCREEN_BRIGHTNESS_MODE_AUTOMATIC
                    )
                } else {
                    Settings.System.putInt(
                        contentResolver,
                        Settings.System.SCREEN_BRIGHTNESS_MODE,
                        Settings.System.SCREEN_BRIGHTNESS_MODE_MANUAL
                    )
                    val maxB = getMaxBrightness()
                    val target = (value.coerceIn(0.05, 1.0) * maxB).toInt().coerceIn(1, maxB)
                    Settings.System.putInt(
                        contentResolver,
                        Settings.System.SCREEN_BRIGHTNESS,
                        target
                    )
                }
                runOnUiThread {
                    val attrs = window.attributes
                    attrs.screenBrightness = WindowManager.LayoutParams.BRIGHTNESS_OVERRIDE_NONE
                    window.attributes = attrs
                }
                return
            } catch (_: Exception) {
                // Fall back to window brightness override
            }
        }
        runOnUiThread {
            val attrs = window.attributes
            attrs.screenBrightness = if (value < 0.0) {
                WindowManager.LayoutParams.BRIGHTNESS_OVERRIDE_NONE
            } else {
                value.toFloat().coerceIn(0.02f, 1.0f)
            }
            window.attributes = attrs
        }
    }

    private fun readSystemBrightnessMap(): Map<String, Any>? {
        return try {
            val raw = Settings.System.getInt(
                contentResolver,
                Settings.System.SCREEN_BRIGHTNESS,
                128
            )
            val effectiveMax = getMaxBrightness()
            val normalized = (raw.toFloat() / effectiveMax.toFloat()).coerceIn(0.05f, 1.0f)
            val mode = Settings.System.getInt(
                contentResolver,
                Settings.System.SCREEN_BRIGHTNESS_MODE,
                Settings.System.SCREEN_BRIGHTNESS_MODE_MANUAL
            )
            mapOf(
                "brightness" to normalized.toDouble(),
                "autoMode" to (mode == Settings.System.SCREEN_BRIGHTNESS_MODE_AUTOMATIC)
            )
        } catch (_: Exception) {
            null
        }
    }

    private fun registerBrightnessObserver() {
        unregisterBrightnessObserver()
        val obs = object : ContentObserver(Handler(Looper.getMainLooper())) {
            override fun onChange(selfChange: Boolean) {
                readSystemBrightnessMap()?.let { brightnessSink?.success(it) }
            }
        }
        brightnessObserver = obs
        try {
            contentResolver.registerContentObserver(
                Settings.System.getUriFor(Settings.System.SCREEN_BRIGHTNESS),
                false,
                obs
            )
            contentResolver.registerContentObserver(
                Settings.System.getUriFor(Settings.System.SCREEN_BRIGHTNESS_MODE),
                false,
                obs
            )
        } catch (_: Exception) {
            // Ignore on restricted ROMs
        }
    }

    private fun unregisterBrightnessObserver() {
        brightnessObserver?.let {
            try {
                contentResolver.unregisterContentObserver(it)
            } catch (_: Exception) {
            }
        }
        brightnessObserver = null
    }

    private fun setWakelock(enabled: Boolean) {
        runOnUiThread {
            if (enabled) {
                window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
            } else {
                window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
            }
        }
    }

    private fun registerProximity() {
        val sensor = proximitySensor ?: return
        sensorManager?.registerListener(this, sensor, SensorManager.SENSOR_DELAY_NORMAL)
    }

    private fun unregisterProximity() {
        sensorManager?.unregisterListener(this)
    }

    override fun onResume() {
        super.onResume()
        if (proximitySink != null) {
            registerProximity()
        }
    }

    override fun onPause() {
        unregisterProximity()
        super.onPause()
    }

    override fun onDestroy() {
        unregisterBrightnessObserver()
        super.onDestroy()
    }

    override fun onSensorChanged(event: SensorEvent?) {
        if (event?.sensor?.type != Sensor.TYPE_PROXIMITY) return
        val maxRange = proximitySensor?.maximumRange ?: 5.0f
        val distance = event.values.firstOrNull() ?: return
        val isNear = distance < maxRange && distance < 5.0f
        if (lastNear != isNear) {
            lastNear = isNear
            proximitySink?.success(isNear)
        }
    }

    override fun onAccuracyChanged(sensor: Sensor?, accuracy: Int) {
        // Not needed
    }
}
