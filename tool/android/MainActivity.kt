package id.my.ran.evelyn

import android.content.Intent
import android.net.Uri
import android.provider.Settings
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : AudioServiceActivity() {
    private var linkCh: MethodChannel? = null
    private var pending: String? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        pending = intent?.data?.toString()
        val lc = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "evelyn/link")
        linkCh = lc
        lc.setMethodCallHandler { call, result ->
            if (call.method == "initial") { result.success(pending); pending = null }
            else result.notImplemented()
        }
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
                "glass" -> {
                    Island.setGlass((call.argument<Number>("clear")?.toFloat()) ?: 0.7f)
                    result.success(true)
                }
                "show" -> {
                    Island.setGlass((call.argument<Number>("clear")?.toFloat()) ?: 0.7f)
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

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        val u = intent.data?.toString()
        if (u != null) linkCh?.invokeMethod("link", u)
    }
}
