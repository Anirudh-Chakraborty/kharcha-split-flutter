package com.example.kharcha

import android.content.Intent
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var pushChannel: MethodChannel? = null
    private var invitations: MethodChannel? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        configurePush(flutterEngine)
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

    private var permissionReply: MethodChannel.Result? = null

    private fun configurePush(engine: FlutterEngine) {
        val push = MethodChannel(engine.dartExecutor.binaryMessenger, "kharcha/push")
        pushChannel = push
        LedgerMessages.channel = java.lang.ref.WeakReference(push)
        push.setMethodCallHandler { call, result ->
            when (call.method) {
                "clear" -> {
                    permissionReply?.error("CANCELLED", null, null)
                    permissionReply = null
                    LedgerMessages.clear(this)
                    result.success(null)
                }
                "sync" -> register(result, false)
                "enable" -> {
                    if (android.os.Build.VERSION.SDK_INT >= 33 &&
                        checkSelfPermission(android.Manifest.permission.POST_NOTIFICATIONS) != 0) {
                        permissionReply = result
                        requestPermissions(arrayOf(android.Manifest.permission.POST_NOTIFICATIONS), 771)
                    } else register(result, true)
                }
                else -> result.notImplemented()
            }
        }
    }

    override fun onRequestPermissionsResult(code: Int, permissions: Array<out String>, results: IntArray) {
        super.onRequestPermissionsResult(code, permissions, results)
        if (code != 771) return
        val reply = permissionReply ?: return
        permissionReply = null
        if (results.firstOrNull() == 0) register(reply, true)
        else reply.error("DENIED", null, null)
    }

    private fun register(reply: MethodChannel.Result, enable: Boolean) {
        val prefs = getSharedPreferences("push", 0)
        if (enable) prefs.edit().putString("binding", java.util.UUID.randomUUID().toString()).apply()
        val binding = prefs.getString("binding", null)
        if (binding == null) {
            reply.success(null)
            return
        }
        com.google.firebase.messaging.FirebaseMessaging.getInstance().token.addOnCompleteListener { task ->
            if (task.isSuccessful && prefs.getString("binding", null) == binding)
                reply.success(mapOf("token" to task.result, "binding" to binding))
            else reply.error("UNAVAILABLE", null, null)
        }
    }
}
