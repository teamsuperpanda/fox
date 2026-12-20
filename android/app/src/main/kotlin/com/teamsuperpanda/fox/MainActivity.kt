package com.teamsuperpanda.fox

import android.content.Intent
import android.os.Bundle
import androidx.core.view.WindowCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var shareChannel: MethodChannel? = null
    private var shareReady = false
    private val pendingShares = mutableListOf<Map<String, Any>>()

    override fun onCreate(savedInstanceState: Bundle?) {
        WindowCompat.setDecorFitsSystemWindows(window, false)
        super.onCreate(savedInstanceState)
        // A restored activity already carries the share it was launched with.
        if (savedInstanceState == null) handleShareIntent(intent)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        shareChannel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            SHARE_CHANNEL
        ).also { channel ->
            channel.setMethodCallHandler { call, result ->
                when (call.method) {
                    "listen" -> {
                        shareReady = true
                        val queued = pendingShares.toList()
                        pendingShares.clear()
                        result.success(queued)
                    }
                    "stop" -> {
                        shareReady = false
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
        }
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            FoxWidgetStore.CHANNEL,
        ).setMethodCallHandler { call, result ->
            if (call.method == "sync") {
                val json = call.arguments as? String
                if (json == null) {
                    result.error("bad_args", "Expected a snapshot JSON string", null)
                    return@setMethodCallHandler
                }
                FoxWidgetStore.save(this, json)
                FoxWidgetProvider.updateAllWidgets(this)
                result.success(null)
            } else {
                result.notImplemented()
            }
        }
    }

    // App-icon shortcuts (res/xml/shortcuts.xml) launch this activity with a
    // fox:// VIEW intent, the same intent a deep link sends. FlutterActivity
    // hands both the launch intent and onNewIntent to the app_links plugin, so
    // shortcuts feed the single Dart deep-link handler like any other link.
    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        handleShareIntent(intent)
    }

    private fun handleShareIntent(intent: Intent?) {
        val payload = extractSharePayload(intent) ?: return
        if (shareReady) {
            shareChannel?.invokeMethod("share", payload)
        } else {
            pendingShares.add(payload)
        }
    }

    private fun extractSharePayload(intent: Intent?): Map<String, Any>? {
        if (intent == null) return null
        val action = intent.action
        if (action != Intent.ACTION_SEND && action != Intent.ACTION_SEND_MULTIPLE) {
            return null
        }
        val mimeType = intent.type
        if (mimeType != null && !mimeType.startsWith("text/")) return null

        val items = mutableListOf<String>()
        when (val extra = intent.extras?.get(Intent.EXTRA_TEXT)) {
            is CharSequence -> if (extra.isNotEmpty()) items.add(extra.toString())
            is Iterable<*> -> for (value in extra) {
                if (value is CharSequence) items.add(value.toString())
            }
            is Array<*> -> for (value in extra) {
                if (value is CharSequence) items.add(value.toString())
            }
        }

        val cleaned = items.map { it.trim() }.filter { it.isNotEmpty() }
        if (cleaned.isEmpty()) return null
        return mapOf("items" to cleaned)
    }

    companion object {
        private const val SHARE_CHANNEL = "fox/share"
    }
}
