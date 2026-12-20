package com.teamsuperpanda.fox

import android.content.Intent
import android.os.Bundle
import androidx.core.view.WindowCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        WindowCompat.setDecorFitsSystemWindows(window, false)
        super.onCreate(savedInstanceState)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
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
    }
}
