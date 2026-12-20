package com.teamsuperpanda.fox

import android.content.Intent
import android.os.Bundle
import androidx.core.view.WindowCompat
import io.flutter.embedding.android.FlutterActivity

class MainActivity : FlutterActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        WindowCompat.setDecorFitsSystemWindows(window, false)
        super.onCreate(savedInstanceState)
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
