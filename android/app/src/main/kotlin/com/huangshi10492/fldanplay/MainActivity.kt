package com.huangshi10492.fldanplay

import android.content.Context
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    companion object {
        private const val PREFS_NAME = "engine_config"
        private const val KEY_ENABLE_IMPELLER = "enable_impeller"
        private const val CHANNEL = "fldanplay/engine"
    }

    private fun isImpellerEnabled(): Boolean =
        getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            .getBoolean(KEY_ENABLE_IMPELLER, true)

    override fun getFlutterEngineFlags(): List<String> {
        val flags = super.getFlutterEngineFlags().toMutableList()
        flags.add("--enable-impeller=${isImpellerEnabled()}")
        return flags
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "setImpellerEnabled" -> {
                        val enabled = call.arguments as? Boolean
                        if (enabled == null) {
                            result.error("INVALID_ARGUMENT", "Expected a boolean", null)
                        } else {
                            getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
                                .edit()
                                .putBoolean(KEY_ENABLE_IMPELLER, enabled)
                                .apply()
                            result.success(null)
                        }
                    }
                    "isImpellerEnabled" -> result.success(isImpellerEnabled())
                    else -> result.notImplemented()
                }
            }
    }
}
