package com.example.suraksha

import android.content.Context
import android.os.Build
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {

    private val CHANNEL = "suraksha/vibration"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            CHANNEL
        ).setMethodCallHandler { call, result ->

            when (call.method) {

                "vibrateSos" -> {
                    try {
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                            val vibratorManager =
                                getSystemService(Context.VIBRATOR_MANAGER_SERVICE)
                                        as VibratorManager

                            val vibrator = vibratorManager.defaultVibrator

                            vibrator.vibrate(
                                VibrationEffect.createOneShot(
                                    10000,
                                    VibrationEffect.DEFAULT_AMPLITUDE
                                )
                            )

                        } else {
                            @Suppress("DEPRECATION")
                            val vibrator =
                                getSystemService(Context.VIBRATOR_SERVICE)
                                        as Vibrator

                            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                                vibrator.vibrate(
                                    VibrationEffect.createOneShot(
                                        10000,
                                        VibrationEffect.DEFAULT_AMPLITUDE
                                    )
                                )
                            } else {
                                @Suppress("DEPRECATION")
                                vibrator.vibrate(10000)
                            }
                        }

                        result.success(true)

                    } catch (e: Exception) {
                        result.error(
                            "VIBRATION_ERROR",
                            e.message,
                            null
                        )
                    }
                }

                "stopVibration" -> {
                    try {
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                            val vibratorManager =
                                getSystemService(Context.VIBRATOR_MANAGER_SERVICE)
                                        as VibratorManager

                            vibratorManager.defaultVibrator.cancel()

                        } else {
                            @Suppress("DEPRECATION")
                            val vibrator =
                                getSystemService(Context.VIBRATOR_SERVICE)
                                        as Vibrator

                            vibrator.cancel()
                        }

                        result.success(true)

                    } catch (e: Exception) {
                        result.error(
                            "STOP_VIBRATION_ERROR",
                            e.message,
                            null
                        )
                    }
                }

                else -> {
                    result.notImplemented()
                }
            }
        }
    }
}