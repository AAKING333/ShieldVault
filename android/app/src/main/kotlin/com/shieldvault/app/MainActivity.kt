package com.shieldvault.app

import android.app.Activity
import android.content.ClipData
import android.content.Intent
import android.Manifest
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.Bundle
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.util.UUID

class MainActivity : FlutterFragmentActivity() {
    private var eventSink: EventChannel.EventSink? = null
    private var captureCallbackRegistered = false
    private var shareSession: String? = null
    private var shareName: String? = null
    private var shareMimeType: String? = null
    private var shareBuffer: ByteArrayOutputStream? = null

    private var captureCallback: Any? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        SecureShareStore.clear()
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "shieldvault/security")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "configure" -> {
                        val enabled = call.argument<Boolean>("blockCapture") ?: true
                        configureCaptureBlocking(enabled)
                        result.success(null)
                    }
                    "capabilities" -> result.success(captureCapabilities())
                    "beginSecureShare" -> {
                        runCatching { beginSecureShare(call) }
                            .onSuccess(result::success)
                            .onFailure { error -> result.error("share_start_failed", error.message, null) }
                    }
                    "appendSecureShare" -> {
                        runCatching { appendSecureShare(call) }
                            .onSuccess { result.success(null) }
                            .onFailure { error -> result.error("share_append_failed", error.message, null) }
                    }
                    "finishSecureShare" -> {
                        runCatching { finishSecureShare(call) }
                            .onSuccess { result.success(null) }
                            .onFailure { error -> result.error("share_finish_failed", error.message, null) }
                    }
                    "cancelSecureShare" -> {
                        clearPendingShare()
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }

        EventChannel(flutterEngine.dartExecutor.binaryMessenger, "shieldvault/security_events")
            .setStreamHandler(object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    eventSink = events
                }

                override fun onCancel(arguments: Any?) {
                    eventSink = null
                }
            })
    }

    override fun onStart() {
        super.onStart()
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE && !captureCallbackRegistered) {
            val callback = object : Activity.ScreenCaptureCallback {
                override fun onScreenCaptured() {
                    eventSink?.success(mapOf("type" to "screenshot"))
                }
            }
            runCatching { registerScreenCaptureCallback(mainExecutor, callback) }
                .onSuccess {
                    captureCallback = callback
                    captureCallbackRegistered = true
                }
        }
    }

    override fun onStop() {
        val callback = captureCallback
        if (captureCallbackRegistered && callback != null) {
            runCatching { unregisterScreenCaptureCallback(callback as Activity.ScreenCaptureCallback) }
            captureCallback = null
            captureCallbackRegistered = false
        }
        super.onStop()
    }

    override fun onDestroy() {
        clearPendingShare()
        val callback = captureCallback
        if (captureCallbackRegistered && callback != null) {
            runCatching { unregisterScreenCaptureCallback(callback as Activity.ScreenCaptureCallback) }
            captureCallback = null
            captureCallbackRegistered = false
        }
        super.onDestroy()
    }

    private fun configureCaptureBlocking(enabled: Boolean) {
        (application as ShieldVaultApplication).setCaptureBlocking(enabled)
        if (enabled) {
            window.addFlags(android.view.WindowManager.LayoutParams.FLAG_SECURE)
        } else {
            window.clearFlags(android.view.WindowManager.LayoutParams.FLAG_SECURE)
        }
    }

    private fun captureCapabilities(): Map<String, Any> {
        val callbackSupported = Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE &&
            checkSelfPermission(Manifest.permission.DETECT_SCREEN_CAPTURE) == PackageManager.PERMISSION_GRANTED
        return mapOf(
            "android" to true,
            "captureCallback" to callbackSupported,
            "secureFlag" to true,
            "apiLevel" to Build.VERSION.SDK_INT,
        )
    }

    private fun beginSecureShare(call: MethodCall): String {
        clearPendingShare()
        val rawName = call.argument<String>("name")?.trim().orEmpty()
        require(rawName.isNotEmpty() && rawName.length <= 160) { "Invalid document name" }
        val mimeType = call.argument<String>("mimeType").orEmpty()
        require(mimeType == "image/jpeg" || mimeType == "image/png") { "Unsupported document type" }
        val safeName = rawName.substringAfterLast('/')
            .replace(Regex("[^A-Za-z0-9 _.-]"), "_")
            .ifEmpty { "document.jpg" }
        val session = UUID.randomUUID().toString()
        shareSession = session
        shareName = safeName
        shareMimeType = mimeType
        shareBuffer = ByteArrayOutputStream()
        return session
    }

    private fun appendSecureShare(call: MethodCall) {
        val session = call.argument<String>("session")
        require(session != null && session == shareSession) { "Invalid sharing session" }
        val chunk = call.argument<ByteArray>("chunk")
        require(chunk != null && chunk.size <= 512 * 1024) { "Invalid document chunk" }
        val buffer = shareBuffer ?: throw IllegalStateException("Sharing session is not active")
        require(buffer.size() + chunk.size <= 32 * 1024 * 1024) { "Document exceeds the sharing limit" }
        buffer.write(chunk)
    }

    private fun finishSecureShare(call: MethodCall) {
        val session = call.argument<String>("session")
        require(session != null && session == shareSession) { "Invalid sharing session" }
        val name = shareName ?: throw IllegalStateException("Sharing session is not active")
        val mimeType = shareMimeType ?: throw IllegalStateException("Sharing session is not active")
        val bytes = shareBuffer?.toByteArray() ?: throw IllegalStateException("Sharing session is not active")
        require(bytes.isNotEmpty()) { "Document is empty" }
        clearPendingShare()

        val token = SecureShareStore.put(bytes, name, mimeType)
        val uri = Uri.parse("content://$packageName.secure_documents/$token")
        val send = Intent(Intent.ACTION_SEND).apply {
            type = mimeType
            putExtra(Intent.EXTRA_STREAM, uri)
            clipData = ClipData.newRawUri(name, uri)
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
        }
        try {
            startActivity(Intent.createChooser(send, "Share protected document"))
        } catch (error: Exception) {
            SecureShareStore.remove(token)
            throw error
        } finally {
            bytes.fill(0)
        }
    }

    private fun clearPendingShare() {
        shareSession = null
        shareName = null
        shareMimeType = null
        shareBuffer = null
    }
}
