package com.example.asisten_pribadi

import android.Manifest
import android.content.Context
import android.content.pm.PackageManager
import android.net.ConnectivityManager
import android.net.Network
import android.net.NetworkCapabilities
import android.os.Build
import android.os.Handler
import android.os.Looper
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    companion object {
        private const val CONNECTIVITY_METHOD_CHANNEL =
            "com.example.asisten_pribadi/connectivity_check"
        private const val CONNECTIVITY_EVENT_CHANNEL =
            "com.example.asisten_pribadi/connectivity"
        private const val STORAGE_METHOD_CHANNEL =
            "com.example.asisten_pribadi/storage"
        private const val STORAGE_PERMISSION_REQUEST_CODE = 4208
    }

    private val mainHandler = Handler(Looper.getMainLooper())
    private var pendingStoragePermissionResult: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            STORAGE_METHOD_CHANNEL,
        ).setMethodCallHandler { call, result ->
            if (call.method == "ensureStoragePermission") {
                handleEnsureStoragePermission(result)
            } else {
                result.notImplemented()
            }
        }

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            CONNECTIVITY_METHOD_CHANNEL,
        ).setMethodCallHandler { call, result ->
            if (call.method == "isConnected") {
                result.success(isNetworkConnected())
            } else {
                result.notImplemented()
            }
        }

        EventChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            CONNECTIVITY_EVENT_CHANNEL,
        ).setStreamHandler(
            object : EventChannel.StreamHandler {
                private var networkCallback: ConnectivityManager.NetworkCallback? = null

                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    if (events == null) return
                    events.success(isNetworkConnected())

                    if (Build.VERSION.SDK_INT < Build.VERSION_CODES.N) {
                        return
                    }
                    val cm = getSystemService(Context.CONNECTIVITY_SERVICE)
                        as? ConnectivityManager ?: return
                    val callback = object : ConnectivityManager.NetworkCallback() {
                        override fun onAvailable(network: Network) {
                            mainHandler.post { events.success(true) }
                        }

                        override fun onCapabilitiesChanged(
                            network: Network,
                            networkCapabilities: NetworkCapabilities,
                        ) {
                            val hasInternet = networkCapabilities.hasCapability(
                                NetworkCapabilities.NET_CAPABILITY_INTERNET,
                            )
                            mainHandler.post { events.success(hasInternet) }
                        }

                        override fun onLost(network: Network) {
                            mainHandler.post { events.success(isNetworkConnected()) }
                        }
                    }
                    networkCallback = callback
                    try {
                        cm.registerDefaultNetworkCallback(callback)
                    } catch (_: Exception) {
                        // Fall back cleanly if OEM blocks network callback registration.
                    }
                }

                override fun onCancel(arguments: Any?) {
                    val callback = networkCallback ?: return
                    networkCallback = null
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
                        val cm = getSystemService(Context.CONNECTIVITY_SERVICE)
                            as? ConnectivityManager
                        try {
                            cm?.unregisterNetworkCallback(callback)
                        } catch (_: Exception) {
                            // Ignore already unregistered callback.
                        }
                    }
                }
            },
        )
    }

    private fun isNetworkConnected(): Boolean {
        val cm = getSystemService(Context.CONNECTIVITY_SERVICE)
            as? ConnectivityManager ?: return true
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            val active = cm.activeNetwork ?: return false
            val caps = cm.getNetworkCapabilities(active) ?: return false
            caps.hasCapability(NetworkCapabilities.NET_CAPABILITY_INTERNET) &&
                (caps.hasTransport(NetworkCapabilities.TRANSPORT_WIFI) ||
                    caps.hasTransport(NetworkCapabilities.TRANSPORT_CELLULAR) ||
                    caps.hasTransport(NetworkCapabilities.TRANSPORT_ETHERNET) ||
                    caps.hasTransport(NetworkCapabilities.TRANSPORT_VPN))
        } else {
            @Suppress("DEPRECATION")
            cm.activeNetworkInfo?.isConnected == true
        }
    }

    private fun handleEnsureStoragePermission(result: MethodChannel.Result) {
        // Android 11+ (API 30+) uses Storage Access Framework (ACTION_CREATE_DOCUMENT)
        // via user folder/document selection, which grants write access directly without
        // needing legacy WRITE_EXTERNAL_STORAGE.
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R ||
            Build.VERSION.SDK_INT < Build.VERSION_CODES.M
        ) {
            result.success(true)
            return
        }

        val writeGranted = checkSelfPermission(Manifest.permission.WRITE_EXTERNAL_STORAGE) ==
            PackageManager.PERMISSION_GRANTED
        if (writeGranted) {
            result.success(true)
            return
        }

        pendingStoragePermissionResult?.error(
            "CANCELLED",
            "Superseded by another storage permission request",
            null,
        )
        pendingStoragePermissionResult = result
        requestPermissions(
            arrayOf(
                Manifest.permission.READ_EXTERNAL_STORAGE,
                Manifest.permission.WRITE_EXTERNAL_STORAGE,
            ),
            STORAGE_PERMISSION_REQUEST_CODE,
        )
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        if (requestCode == STORAGE_PERMISSION_REQUEST_CODE) {
            val granted = grantResults.isNotEmpty() &&
                grantResults.any { it == PackageManager.PERMISSION_GRANTED } &&
                checkSelfPermission(Manifest.permission.WRITE_EXTERNAL_STORAGE) ==
                PackageManager.PERMISSION_GRANTED
            pendingStoragePermissionResult?.success(granted)
            pendingStoragePermissionResult = null
            return
        }
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
    }
}
