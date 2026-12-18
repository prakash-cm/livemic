package com.vobottechnology.livemic

import android.Manifest
import android.content.pm.PackageManager
import android.util.Log
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {

    companion object {
        private const val CHANNEL = "com.vobottechnology.livemic/audio"
        private const val MIC_PERMISSION_REQUEST = 1001

        private var libraryLoaded = false

        init {
            try {
                System.loadLibrary("livemic_audio")
                libraryLoaded = true
            } catch (e: UnsatisfiedLinkError) {
                Log.e("LiveMic", "Native library load failed", e)
            }
        }
    }

    private external fun nativeStart(): Boolean
    private external fun nativeStop()
    private external fun nativeEngineStatus(): String

    private var pendingStartResult: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            CHANNEL
        ).setMethodCallHandler { call, result ->

            if (!libraryLoaded) {
                result.error("NATIVE_LIBRARY_MISSING", "Native library unavailable", null)
                return@setMethodCallHandler
            }

            when (call.method) {
                "start" -> {
                    if (ContextCompat.checkSelfPermission(
                            this,
                            Manifest.permission.RECORD_AUDIO
                        ) == PackageManager.PERMISSION_GRANTED
                    ) {
                        result.success(nativeStart())
                    } else {
                        pendingStartResult = result

                        ActivityCompat.requestPermissions(
                            this,
                            arrayOf(Manifest.permission.RECORD_AUDIO),
                            MIC_PERMISSION_REQUEST
                        )
                    }
                }

                "stop" -> {
                    nativeStop()
                    result.success(true)
                }

                "status" -> {
                    result.success(nativeEngineStatus())
                }

                else -> result.notImplemented()
            }
        }
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)

        if (requestCode == MIC_PERMISSION_REQUEST) {
            val result = pendingStartResult
            pendingStartResult = null

            if (grantResults.isNotEmpty() &&
                grantResults[0] == PackageManager.PERMISSION_GRANTED
            ) {
                result?.success(nativeStart())
            } else {
                result?.error(
                    "MIC_PERMISSION_DENIED",
                    "Microphone permission is required.",
                    null
                )
            }
        }
    }
}