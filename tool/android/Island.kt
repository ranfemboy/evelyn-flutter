package id.my.ran.evelyn

import android.content.Context
import android.graphics.BitmapFactory
import android.graphics.Color
import android.graphics.Outline
import android.graphics.PixelFormat
import android.graphics.drawable.GradientDrawable
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import android.text.TextUtils
import android.view.Gravity
import android.view.MotionEvent
import android.view.View
import android.view.ViewOutlineProvider
import android.view.WindowManager
import android.widget.ImageButton
import android.widget.ImageView
import android.widget.LinearLayout
import android.widget.TextView
import io.flutter.plugin.common.MethodChannel
import java.net.URL

@Suppress("DEPRECATION")
object Island {
    var channel: MethodChannel? = null
    private val main = Handler(Looper.getMainLooper())
    private var wm: WindowManager? = null
    private var root: LinearLayout? = null
    private var lp: WindowManager.LayoutParams? = null
    private var tTitle: TextView? = null
    private var tArtist: TextView? = null
    private var img: ImageView? = null
    private var play: ImageButton? = null
    private var lastThumb: String? = null

    private fun dp(c: Context, v: Int) = (v * c.resources.displayMetrics.density).toInt()

    private fun btn(ctx: Context, icon: Int, size: Int, action: String): ImageButton {
        val b = ImageButton(ctx)
        b.setImageResource(icon)
        b.setColorFilter(Color.WHITE)
        b.setBackgroundColor(Color.TRANSPARENT)
        b.layoutParams = LinearLayout.LayoutParams(dp(ctx, size), dp(ctx, size))
        b.setOnClickListener { channel?.invokeMethod("cmd", action) }
        return b
    }

    private fun build(ctx: Context) {
        val w = ctx.getSystemService(Context.WINDOW_SERVICE) as WindowManager
        val r = LinearLayout(ctx)
        r.orientation = LinearLayout.HORIZONTAL
        r.gravity = Gravity.CENTER_VERTICAL
        r.setPadding(dp(ctx, 10), dp(ctx, 8), dp(ctx, 10), dp(ctx, 8))
        val bg = GradientDrawable()
        bg.setColor(Color.parseColor("#F2000000"))
        bg.cornerRadius = dp(ctx, 40).toFloat()
        bg.setStroke(dp(ctx, 1), Color.parseColor("#33FFFFFF"))
        r.background = bg

        val im = ImageView(ctx)
        im.layoutParams = LinearLayout.LayoutParams(dp(ctx, 44), dp(ctx, 44))
        im.scaleType = ImageView.ScaleType.CENTER_CROP
        im.setBackgroundColor(Color.parseColor("#222222"))
        im.clipToOutline = true
        im.outlineProvider = object : ViewOutlineProvider() {
            override fun getOutline(v: View, o: Outline) { o.setOval(0, 0, v.width, v.height) }
        }

        val col = LinearLayout(ctx)
        col.orientation = LinearLayout.VERTICAL
        val cl = LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f)
        cl.marginStart = dp(ctx, 12)
        col.layoutParams = cl
        val t1 = TextView(ctx)
        t1.setTextColor(Color.WHITE); t1.textSize = 14f
        t1.setTypeface(t1.typeface, android.graphics.Typeface.BOLD)
        t1.setSingleLine(true); t1.ellipsize = TextUtils.TruncateAt.END
        val t2 = TextView(ctx)
        t2.setTextColor(Color.parseColor("#9A9A9A")); t2.textSize = 12f
        t2.setSingleLine(true); t2.ellipsize = TextUtils.TruncateAt.END
        col.addView(t1); col.addView(t2)

        val prev = btn(ctx, android.R.drawable.ic_media_previous, 40, "prev")
        val pl = btn(ctx, android.R.drawable.ic_media_play, 44, "toggle")
        val next = btn(ctx, android.R.drawable.ic_media_next, 40, "next")

        r.addView(im); r.addView(col); r.addView(prev); r.addView(pl); r.addView(next)

        val type = if (Build.VERSION.SDK_INT >= 26) WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY
                   else WindowManager.LayoutParams.TYPE_PHONE
        val p = WindowManager.LayoutParams(
            ctx.resources.displayMetrics.widthPixels - dp(ctx, 24),
            WindowManager.LayoutParams.WRAP_CONTENT, type,
            WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or WindowManager.LayoutParams.FLAG_NOT_TOUCH_MODAL,
            PixelFormat.TRANSLUCENT)
        p.gravity = Gravity.TOP or Gravity.CENTER_HORIZONTAL
        p.y = dp(ctx, 28)

        var sx = 0f; var sy = 0f; var ox = 0; var oy = 0
        r.setOnTouchListener { _, e ->
            when (e.action) {
                MotionEvent.ACTION_DOWN -> { sx = e.rawX; sy = e.rawY; ox = p.x; oy = p.y }
                MotionEvent.ACTION_MOVE -> {
                    p.x = ox + (e.rawX - sx).toInt()
                    p.y = maxOf(0, oy + (e.rawY - sy).toInt())
                    try { w.updateViewLayout(r, p) } catch (_: Exception) {}
                }
            }
            true
        }
        wm = w; root = r; lp = p; tTitle = t1; tArtist = t2; img = im; play = pl
    }

    fun show(ctx: Context, title: String, artist: String, thumb: String?, playing: Boolean) {
        main.post {
            try {
                if (!Settings.canDrawOverlays(ctx)) return@post
                if (root == null) build(ctx)
                tTitle?.text = title
                tArtist?.text = artist
                play?.setImageResource(if (playing) android.R.drawable.ic_media_pause else android.R.drawable.ic_media_play)
                if (root?.parent == null) wm?.addView(root, lp)
                if (thumb != null && thumb != lastThumb) {
                    lastThumb = thumb
                    Thread {
                        try {
                            val bmp = BitmapFactory.decodeStream(URL(thumb).openStream())
                            main.post { img?.setImageBitmap(bmp) }
                        } catch (_: Exception) {}
                    }.start()
                }
            } catch (_: Exception) {}
        }
    }

    fun hide() {
        main.post {
            try { if (root?.parent != null) wm?.removeView(root) } catch (_: Exception) {}
        }
    }
}
