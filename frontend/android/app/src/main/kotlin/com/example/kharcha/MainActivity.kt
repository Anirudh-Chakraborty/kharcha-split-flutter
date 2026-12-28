package com.example.kharcha

import android.content.Intent
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var invitations: MethodChannel? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        invitations = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "kharcha/invitations")
        invitations?.setMethodCallHandler { call, result ->
            when (call.method) {
                "initial" -> {
                    result.success(invite(intent))
                    intent.data = null
                }
                "share" -> {
                    val send = Intent(Intent.ACTION_SEND).apply {
                        type = "text/plain"
                        putExtra(Intent.EXTRA_TEXT, call.arguments as String)
                    }
                    startActivity(Intent.createChooser(send, "Share invitation"))
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        invite(intent)?.let { invitations?.invokeMethod("open", it) }
    }

    private fun invite(intent: Intent): String? = intent.dataString?.takeIf {
        intent.action == Intent.ACTION_VIEW && Regex("kharcha://join/[A-Fa-f0-9]{20}").matches(it)
    }
}
