package com.openenglish.openenglish_words

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    companion object {
        const val CUTOUT_CHANNEL = "openenglish/cutout"
    }

    private val cutoutModule by lazy { CutoutModule(this) }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CUTOUT_CHANNEL)
            .setMethodCallHandler { call, result ->
                if (call.method == "cutout") {
                    val photoPath = call.argument<String>("photoPath")
                    val outPath = call.argument<String>("outPath")
                    if (photoPath.isNullOrEmpty() || outPath.isNullOrEmpty()) {
                        result.error("BAD_ARGS", "photoPath/outPath 必填", null)
                        return@setMethodCallHandler
                    }
                    cutoutModule.cutoutAsync(photoPath, outPath) { ok, msg ->
                        if (ok) {
                            result.success(outPath)
                        } else {
                            result.error("CUTOUT_ERROR", msg, null)
                        }
                    }
                } else {
                    result.notImplemented()
                }
            }
    }
}
