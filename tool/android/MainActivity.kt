package id.my.ran.evelyn

import android.content.Intent
import android.net.Uri
import android.provider.Settings
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : AudioServiceActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val ch = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "evelyn/island")
        Island.channel = ch
        ch.setMethodCallHandler { call, result ->
            when (call.method) {
                "has" -> result.success(Settings.canDrawOverlays(this))
                "ask" -> {
                    startActivity(Intent(Settings.ACTION_MANAGE_OVERLAY_PERMISSION,
                        Uri.parse("package:" + packageName)))
                    result.success(true)
                }
                "show" -> {
                    Island.show(applicationContext, call.argument<String>("title") ?: "",
                        call.argument<String>("artist") ?: "", call.argument<String>("thumb"),
                        call.argument<Boolean>("playing") ?: false,
                        call.argument<Number>("pos")?.toLong() ?: 0L,
                        call.argument<Number>("dur")?.toLong() ?: 0L)
                    result.success(true)
                }
                "hide" -> { Island.hide(); result.success(true) }
                else -> result.notImplemented()
            }
        }
    }
}
