package com.teamsuperpanda.fox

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
}
