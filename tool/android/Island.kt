package id.my.ran.evelyn

import android.animation.Animator
import android.animation.AnimatorListenerAdapter
import android.animation.ValueAnimator
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.graphics.*
import android.graphics.drawable.GradientDrawable
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.PowerManager
import android.os.SystemClock
import android.provider.Settings
import android.text.TextUtils
import android.view.*
import android.view.animation.AccelerateInterpolator
import android.view.animation.OvershootInterpolator
import android.widget.*
import io.flutter.plugin.common.MethodChannel
import java.net.URL
import kotlin.math.*

// ===== SEMUA ANGKA TWEAK ADA DI SINI =====
object IslandCfg {
    const val A_W = 126; const val A_H = 37          // dp, state A
    const val B_H = 70; const val C_H = 180          // dp, state B & C
    const val WIDTH_FRAC = 0.9f                      // lebar B & C
    const val R_B = 36f; const val R_C = 44f         // radius dp
    const val RESP_LEAD = 0.36f; const val RESP_LAG = 0.42f
    const val DAMP = 0.80f; const val RESP_SCALE = 0.4f
    const val BLUR_MAX = 10f; const val STAGGER_MS = 40L; const val SWAP_MS = 150L
    const val AUTO_COLLAPSE_MS = 6000L
    const val TINT_ALPHA = 120                       // 58% (mode fallback)
    const val SHEEN_TOP = 64; const val SHEEN_BOTTOM = 8   // 16% -> 4%
    const val BORDER_TOP = 130; const val BORDER_BOTTOM = 28 // 35% -> 8%
    const val GLOW_MS = 700f; const val SHINE_MS = 700f
    const val BOUNCE = 0.05f
    const val PRESS_ISLAND = 1.04f; const val PRESS_BTN = 0.94f
    val ACCENT = Color.WHITE
    @Volatile var clear = 0.7f
}

class Spring(var x: Float) {
    var target = x; var v = 0f; var response = 0.4f; var damping = IslandCfg.DAMP
    fun step(dt: Float) {
        val w = (2.0 * Math.PI / response).toFloat()
        val k = w * w; val c = 2f * damping * w
        var t = dt
        while (t > 0f) {
            val h = min(t, 0.004f)
            v += (-k * (x - target) - c * v) * h
            x += v * h
            t -= h
        }
    }
    fun settled(e: Float) = abs(x - target) < e && abs(v) < e * 6f
}

class Wave(c: Context) : View(c) {
    var amp = 0.12f
    private val p = Paint(Paint.ANTI_ALIAS_FLAG).apply { color = IslandCfg.ACCENT; strokeCap = Paint.Cap.ROUND }
    private val per = floatArrayOf(0.5f, 0.7f, 0.9f, 0.6f, 0.8f)
    override fun onDraw(cv: Canvas) {
        val n = 5; val w = width.toFloat(); val h = height.toFloat()
        val bw = w / (n * 2 - 1); p.strokeWidth = bw
        val t = if (Island.reduce) 0f else System.nanoTime() / 1e9f
        for (i in 0 until n) {
            val a = if (Island.reduce) 0.5f else 0.5f + 0.5f * sin(2f * Math.PI.toFloat() * t / per[i] + i * 1.3f)
            val bh = max(bw, h * (0.18f + 0.82f * a * amp))
            val x = bw / 2 + i * bw * 2
            cv.drawLine(x, h / 2 - bh / 2 + bw / 2, x, h / 2 + bh / 2 - bw / 2, p)
        }
    }
}

class OutIcon(c: Context) : View(c) {
    var kind = 0   // 0 speaker, 1 headphone, 2 bluetooth
    private val d = c.resources.displayMetrics.density
    private val p = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        color = Color.WHITE; alpha = 170; style = Paint.Style.STROKE
        strokeWidth = 1.6f * d; strokeCap = Paint.Cap.ROUND; strokeJoin = Paint.Join.ROUND }
    private val cup = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        color = Color.WHITE; alpha = 170; style = Paint.Style.STROKE
        strokeWidth = 3.6f * d; strokeCap = Paint.Cap.ROUND }
    private val am = c.getSystemService(Context.AUDIO_SERVICE) as android.media.AudioManager
    private val cb = object : android.media.AudioDeviceCallback() {
        override fun onAudioDevicesAdded(x: Array<out android.media.AudioDeviceInfo>?) { refresh() }
        override fun onAudioDevicesRemoved(x: Array<out android.media.AudioDeviceInfo>?) { refresh() }
    }
    fun refresh() {
        var k = 0
        try {
            for (x in am.getDevices(android.media.AudioManager.GET_DEVICES_OUTPUTS)) {
                when (x.type) {
                    7, 8, 26, 27 -> k = 2
                    3, 4, 22, 11 -> if (k == 0) k = 1
                }
            }
        } catch (_: Exception) {}
        kind = k; postInvalidate()
    }
    override fun onAttachedToWindow() {
        super.onAttachedToWindow(); refresh()
        try { am.registerAudioDeviceCallback(cb, null) } catch (_: Exception) {}
    }
    override fun onDetachedFromWindow() {
        try { am.unregisterAudioDeviceCallback(cb) } catch (_: Exception) {}
        super.onDetachedFromWindow()
    }
    override fun onDraw(cv: Canvas) {
        val w = width.toFloat(); val h = height.toFloat()
        when (kind) {
            1 -> {
                cv.drawArc(android.graphics.RectF(w * 0.2f, h * 0.12f, w * 0.8f, h * 0.9f), 180f, 180f, false, p)
                cv.drawLine(w * 0.2f, h * 0.51f, w * 0.2f, h * 0.6f, p)
                cv.drawLine(w * 0.8f, h * 0.51f, w * 0.8f, h * 0.6f, p)
                cv.drawLine(w * 0.2f, h * 0.62f, w * 0.2f, h * 0.88f, cup)
                cv.drawLine(w * 0.8f, h * 0.62f, w * 0.8f, h * 0.88f, cup)
            }
            2 -> {
                val q = android.graphics.Path()
                q.moveTo(w * 0.3f, h * 0.3f); q.lineTo(w * 0.7f, h * 0.7f); q.lineTo(w * 0.5f, h * 0.9f)
                q.lineTo(w * 0.5f, h * 0.1f); q.lineTo(w * 0.7f, h * 0.3f); q.lineTo(w * 0.3f, h * 0.7f)
                cv.drawPath(q, p)
            }
            else -> {
                val q = android.graphics.Path()
                q.moveTo(w * 0.1f, h * 0.4f); q.lineTo(w * 0.3f, h * 0.4f); q.lineTo(w * 0.55f, h * 0.2f)
                q.lineTo(w * 0.55f, h * 0.8f); q.lineTo(w * 0.3f, h * 0.6f); q.lineTo(w * 0.1f, h * 0.6f); q.close()
                cv.drawPath(q, p)
                cv.drawArc(android.graphics.RectF(w * 0.4f, h * 0.3f, w * 0.9f, h * 0.7f), -50f, 100f, false, p)
            }
        }
    }
}

class Ring(c: Context) : View(c) {
    private val d = c.resources.displayMetrics.density
    private val tr = Paint(Paint.ANTI_ALIAS_FLAG).apply { style = Paint.Style.STROKE; color = Color.argb(60, 255, 255, 255); strokeWidth = 2.5f * d }
    private val fl = Paint(Paint.ANTI_ALIAS_FLAG).apply { style = Paint.Style.STROKE; color = IslandCfg.ACCENT; strokeWidth = 2.5f * d; strokeCap = Paint.Cap.ROUND }
    private val r = RectF()
    override fun onDraw(cv: Canvas) {
        val i = 1.5f * d
        r.set(i, i, width - i, height - i)
        cv.drawArc(r, 0f, 360f, false, tr)
        cv.drawArc(r, -90f, Island.prog() * 360f, false, fl)
    }
}

class Bar(c: Context) : View(c) {
    private val d = c.resources.displayMetrics.density
    private val tr = Paint(Paint.ANTI_ALIAS_FLAG).apply { color = Color.argb(60, 255, 255, 255) }
    private val fl = Paint(Paint.ANTI_ALIAS_FLAG).apply { color = Color.WHITE }
    private val r = RectF()
    override fun onDraw(cv: Canvas) {
        val h = 4f * d; val y = (height - h) / 2f
        r.set(0f, y, width.toFloat(), y + h); cv.drawRoundRect(r, h / 2, h / 2, tr)
        r.set(0f, y, max(h, width * Island.prog()), y + h); cv.drawRoundRect(r, h / 2, h / 2, fl)
    }
}

class Glass(c: Context) : FrameLayout(c) {
    var radius = 0f; var glow = 0f; var shine = 1f
    private val d = c.resources.displayMetrics.density
    private val rect = RectF(); private val path = Path(); private val br = RectF()
    private val fill = Paint(Paint.ANTI_ALIAS_FLAG)
    private val sheen = Paint(Paint.ANTI_ALIAS_FLAG)
    private val border = Paint(Paint.ANTI_ALIAS_FLAG).apply { style = Paint.Style.STROKE; strokeWidth = d }
    private val topP = Paint(Paint.ANTI_ALIAS_FLAG).apply { style = Paint.Style.STROKE; strokeWidth = d * 1.2f; strokeCap = Paint.Cap.ROUND }
    private val glowP = Paint(Paint.ANTI_ALIAS_FLAG).apply { style = Paint.Style.STROKE; strokeWidth = 2f * d }
    private val shineP = Paint(Paint.ANTI_ALIAS_FLAG)
    private var sw = 0; private var sh = 0
    init { setWillNotDraw(false) }
    override fun dispatchDraw(cv: Canvas) {
        val w = width.toFloat(); val h = height.toFloat()
        if (w < 2f || h < 2f) { super.dispatchDraw(cv); return }
        if (width != sw || height != sh) {
            sw = width; sh = height
            sheen.shader = LinearGradient(0f, 0f, w, h, Color.argb(IslandCfg.SHEEN_TOP, 255, 255, 255),
                Color.argb(IslandCfg.SHEEN_BOTTOM, 255, 255, 255), Shader.TileMode.CLAMP)
            border.shader = LinearGradient(0f, 0f, w, h, Color.argb(IslandCfg.BORDER_TOP, 255, 255, 255),
                Color.argb(IslandCfg.BORDER_BOTTOM, 255, 255, 255), Shader.TileMode.CLAMP)
        }
        rect.set(0f, 0f, w, h)
        path.reset(); path.addRoundRect(rect, radius, radius, Path.Direction.CW)
        cv.save(); cv.clipPath(path)
        val gk = ((1f - IslandCfg.clear) * 1.4f / 0.42f)
        fill.color = Color.argb((IslandCfg.TINT_ALPHA * gk).toInt().coerceIn(0, 255), 0, 0, 0)
        sheen.alpha = (255f * gk).toInt().coerceIn(0, 255)
        cv.drawRect(rect, fill); cv.drawRect(rect, sheen)
        super.dispatchDraw(cv)
        if (shine < 1f) {
            val bw = w * 0.35f; val x = -bw + (w + bw * 2f) * shine
            shineP.shader = LinearGradient(0f, 0f, bw, 0f,
                intArrayOf(0, Color.argb(70, 255, 255, 255), 0), null, Shader.TileMode.CLAMP)
            cv.save(); cv.translate(x, 0f); cv.skew(-0.35f, 0f)
            cv.drawRect(0f, 0f, bw, h, shineP); cv.restore()
        }
        cv.restore()
        br.set(d / 2, d / 2, w - d / 2, h - d / 2)
        cv.drawRoundRect(br, radius, radius, border)
        if (radius * 2 < w) {
            topP.shader = LinearGradient(radius, 0f, w - radius, 0f,
                intArrayOf(0, Color.argb(100, 255, 255, 255), 0), null, Shader.TileMode.CLAMP)
            cv.drawLine(radius, d * 1.4f, w - radius, d * 1.4f, topP)
        }
        if (glow > 0f) {
            glowP.color = Color.argb((glow * 170).toInt(), Color.red(IslandCfg.ACCENT), Color.green(IslandCfg.ACCENT), Color.blue(IslandCfg.ACCENT))
            cv.drawRoundRect(br, radius, radius, glowP)
        }
    }
}

@Suppress("DEPRECATION")
object Island {
    var channel: MethodChannel? = null
    var reduce = false
    fun setGlass(c: Float) { IslandCfg.clear = c.coerceIn(0f, 1f); main.post { glass?.invalidate() } }
    private val main = Handler(Looper.getMainLooper())
    private var appCtx: Context? = null
    private var wm: WindowManager? = null
    private var glass: Glass? = null
    private var holder: FrameLayout? = null
    private var lp: WindowManager.LayoutParams? = null
    private var d = 1f
    private var wB = 0
    private val conts = ArrayList<ViewGroup>()
    private val covers = ArrayList<ImageView>()
    private val titles = ArrayList<TextView>()
    private val artists = ArrayList<TextView>()
    private val plays = ArrayList<ImageButton>()
    private val waves = ArrayList<Wave>()
    private var ring: Ring? = null
    private var bar: Bar? = null
    private var tElapsed: TextView? = null
    private var tRemain: TextView? = null

    private val sw = Spring(0f); private val sh = Spring(0f)
    private val sr = Spring(0f); private val ss = Spring(1f)
    private var state = 0
    private var curTitle = ""; private var lastThumb: String? = null
    private var playing = false; private var posMs = 0L; private var durMs = 0L
    private var stamp = 0L
    private var waveTarget = 0.12f
    private var glow = 0f; private var shine = 1f
    private var hiding = false; private var hideAnim: ValueAnimator? = null
    private var active = false; private var last = 0L
    private var lowPower = false; private var lastSec = -1
    private var lastW = 0; private var lastH = 0

    private fun dp(v: Number) = v.toFloat() * d
    private fun dpi(v: Number) = (v.toFloat() * d).toInt()
    private fun win(w: Int, h: Int) {
        val p = lp ?: return
        if (p.width == w && p.height == h) return
        p.width = w; p.height = h
        try { wm?.updateViewLayout(holder, p) } catch (_: Exception) {}
    }
    private fun go(s: Spring, t: Float) { s.target = t; if (reduce) { s.x = t; s.v = 0f } }
    private val cb = Choreographer.FrameCallback { frame(it) }
    private val collapse = Runnable { if (state == 1) setState(0) }
    private val marquee = Runnable {
        if (!reduce) titles.forEach { it.ellipsize = TextUtils.TruncateAt.MARQUEE; it.marqueeRepeatLimit = -1; it.isSelected = true }
    }

    fun prog(): Float = if (durMs <= 0) 0f else curMs().toFloat() / durMs
    private fun curMs(): Long {
        val b = posMs + if (playing) SystemClock.elapsedRealtime() - stamp else 0L
        return if (durMs > 0) min(b, durMs) else b
    }
    private fun fmt(ms: Long): String { val s = (ms / 1000).toInt(); return "${s / 60}:${(s % 60).toString().padStart(2, '0')}" }

    private fun blur(v: View, r: Float) {
        if (Build.VERSION.SDK_INT >= 31) v.setRenderEffect(
            if (r < 0.5f) null else RenderEffect.createBlurEffect(r, r, Shader.TileMode.CLAMP))
    }
    private fun blurAnim(v: View, from: Float, to: Float, ms: Long) {
        if (Build.VERSION.SDK_INT < 31 || reduce || lowPower) return
        ValueAnimator.ofFloat(from, to).apply { duration = ms; addUpdateListener { blur(v, it.animatedValue as Float) }; start() }
    }

    private fun press(v: View) {
        v.setOnTouchListener { vw, e ->
            when (e.action) {
                MotionEvent.ACTION_DOWN -> vw.animate().scaleX(IslandCfg.PRESS_BTN).scaleY(IslandCfg.PRESS_BTN).setDuration(90).start()
                MotionEvent.ACTION_UP, MotionEvent.ACTION_CANCEL ->
                    vw.animate().scaleX(1f).scaleY(1f).setDuration(260).setInterpolator(OvershootInterpolator(3f)).start()
            }
            false
        }
    }
    private fun gbtn(c: Context, icon: Int, size: Int, cmd: String, big: Boolean): ImageButton = ImageButton(c).apply {
        setImageResource(icon); setColorFilter(Color.WHITE); scaleType = ImageView.ScaleType.FIT_CENTER
        setPadding(size / 4, size / 4, size / 4, size / 4)
        background = GradientDrawable().apply {
            shape = GradientDrawable.OVAL
            setColor(Color.argb(if (big) 41 else 31, 255, 255, 255))
            setStroke(dpi(1), Color.argb(51, 255, 255, 255))
        }
        setOnClickListener { channel?.invokeMethod("cmd", cmd) }
        press(this)
    }
    private fun tv(c: Context, sp: Float, color: Int, bold: Boolean) = TextView(c).apply {
        textSize = sp; setTextColor(color); setSingleLine(true); ellipsize = TextUtils.TruncateAt.END
        isHorizontalFadingEdgeEnabled = true; setFadingEdgeLength(dpi(14))
        if (bold) typeface = Typeface.DEFAULT_BOLD
    }
    private fun cover(c: Context, size: Int) = ImageView(c).apply {
        layoutParams = LinearLayout.LayoutParams(size, size)
        scaleType = ImageView.ScaleType.CENTER_CROP
        setBackgroundColor(Color.argb(51, 255, 255, 255)); clipToOutline = true
        outlineProvider = object : ViewOutlineProvider() {
            override fun getOutline(v: View, o: Outline) { o.setRoundRect(0, 0, v.width, v.height, v.width * 0.24f) }
        }
        covers.add(this)
    }
    private fun logo(c: Context, size: Int) = ImageView(c).apply {
        try { setImageDrawable(c.packageManager.getApplicationIcon(c.packageName)) } catch (_: Exception) {}
        clipToOutline = true
        outlineProvider = object : ViewOutlineProvider() {
            override fun getOutline(v: View, o: Outline) { o.setRoundRect(0, 0, v.width, v.height, v.width * 0.26f) }
        }
        layoutParams = LinearLayout.LayoutParams(size, size)
    }
    private fun wave(c: Context, w: Int, h: Int) = Wave(c).apply { layoutParams = LinearLayout.LayoutParams(w, h); waves.add(this) }

    private fun build(c: Context) {
        appCtx = c; d = c.resources.displayMetrics.density
        wB = (c.resources.displayMetrics.widthPixels * IslandCfg.WIDTH_FRAC).toInt()
        wm = c.getSystemService(Context.WINDOW_SERVICE) as WindowManager
        val g = Glass(c)
        val white65 = Color.argb(166, 255, 255, 255)

        // ---- A: compact ----
        val cA = FrameLayout(c).apply { layoutParams = FrameLayout.LayoutParams(dpi(IslandCfg.A_W), dpi(IslandCfg.A_H), Gravity.CENTER) }
        cA.addView(logo(c, dpi(22)).apply { layoutParams = FrameLayout.LayoutParams(dpi(22), dpi(22), Gravity.START or Gravity.CENTER_VERTICAL).apply { marginStart = dpi(12) } })
        cA.addView(wave(c, dpi(22), dpi(14)).apply { layoutParams = FrameLayout.LayoutParams(dpi(22), dpi(14), Gravity.END or Gravity.CENTER_VERTICAL).apply { marginEnd = dpi(14) } })

        // ---- B: medium ----
        val cB = LinearLayout(c).apply {
            orientation = LinearLayout.HORIZONTAL; gravity = Gravity.CENTER_VERTICAL
            setPadding(dpi(14), 0, dpi(14), 0)
            layoutParams = FrameLayout.LayoutParams(wB, dpi(IslandCfg.B_H), Gravity.CENTER)
        }
        val colB = LinearLayout(c).apply {
            orientation = LinearLayout.VERTICAL
            layoutParams = LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f).apply { marginStart = dpi(12); marginEnd = dpi(8) }
        }
        val aB = tv(c, 12f, white65, false); val tB = tv(c, 16f, Color.WHITE, true)
        colB.addView(aB); colB.addView(tB)
        val ringF = FrameLayout(c).apply { layoutParams = LinearLayout.LayoutParams(dpi(50), dpi(50)) }
        val rg = Ring(c).apply { layoutParams = FrameLayout.LayoutParams(-1, -1) }
        val pB = gbtn(c, android.R.drawable.ic_media_play, dpi(40), "toggle", false)
            .apply { layoutParams = FrameLayout.LayoutParams(dpi(40), dpi(40), Gravity.CENTER) }
        ringF.addView(rg); ringF.addView(pB)
        val nB = gbtn(c, android.R.drawable.ic_media_next, dpi(44), "next", false)
            .apply { layoutParams = LinearLayout.LayoutParams(dpi(44), dpi(44)).apply { marginStart = dpi(6) } }
        cB.addView(cover(c, dpi(46))); cB.addView(colB); cB.addView(ringF); cB.addView(nB)

        // ---- C: expanded ----
        val cC = LinearLayout(c).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(dpi(16), dpi(12), dpi(16), dpi(12))
            layoutParams = FrameLayout.LayoutParams(wB, dpi(IslandCfg.C_H), Gravity.CENTER)
        }
        val top = LinearLayout(c).apply { orientation = LinearLayout.HORIZONTAL; gravity = Gravity.CENTER_VERTICAL
            layoutParams = LinearLayout.LayoutParams(-1, dpi(18)) }
        top.addView(TextClock(c).apply {
            format24Hour = "HH:mm"; format12Hour = "HH:mm"; textSize = 12f
            setTextColor(white65); layoutParams = LinearLayout.LayoutParams(0, -2, 1f)
        })
        top.addView(OutIcon(c).apply { layoutParams = LinearLayout.LayoutParams(dpi(16), dpi(16)).apply { marginEnd = dpi(8) } })
        top.addView(logo(c, dpi(16)))
        val mid = LinearLayout(c).apply { orientation = LinearLayout.HORIZONTAL; gravity = Gravity.CENTER_VERTICAL
            layoutParams = LinearLayout.LayoutParams(-1, dpi(52)).apply { topMargin = dpi(4) } }
        val colC = LinearLayout(c).apply {
            orientation = LinearLayout.VERTICAL
            layoutParams = LinearLayout.LayoutParams(0, -2, 1f).apply { marginStart = dpi(12); marginEnd = dpi(10) }
        }
        val aC = tv(c, 12f, white65, false); val tC = tv(c, 16f, Color.WHITE, true)
        colC.addView(aC); colC.addView(tC)
        mid.addView(cover(c, dpi(52))); mid.addView(colC); mid.addView(wave(c, dpi(26), dpi(20)))
        val br = Bar(c).apply { layoutParams = LinearLayout.LayoutParams(-1, dpi(8)).apply { topMargin = dpi(6) } }
        val times = LinearLayout(c).apply { orientation = LinearLayout.HORIZONTAL
            layoutParams = LinearLayout.LayoutParams(-1, dpi(13)).apply { topMargin = dpi(2) } }
        val te = TextView(c).apply { textSize = 11f; setTextColor(white65); text = "0:00"; layoutParams = LinearLayout.LayoutParams(0, -2, 1f) }
        val trm = TextView(c).apply { textSize = 11f; setTextColor(white65); text = "-0:00" }
        times.addView(te); times.addView(trm)
        val ctl = LinearLayout(c).apply { orientation = LinearLayout.HORIZONTAL; gravity = Gravity.CENTER
            layoutParams = LinearLayout.LayoutParams(-1, 0, 1f) }
        val pv = gbtn(c, android.R.drawable.ic_media_previous, dpi(44), "prev", false).apply { layoutParams = LinearLayout.LayoutParams(dpi(44), dpi(44)) }
        val pC = gbtn(c, android.R.drawable.ic_media_play, dpi(48), "toggle", true)
            .apply { layoutParams = LinearLayout.LayoutParams(dpi(48), dpi(48)).apply { marginStart = dpi(16); marginEnd = dpi(16) } }
        val nC = gbtn(c, android.R.drawable.ic_media_next, dpi(44), "next", false).apply { layoutParams = LinearLayout.LayoutParams(dpi(44), dpi(44)) }
        ctl.addView(pv); ctl.addView(pC); ctl.addView(nC)
        cC.addView(top); cC.addView(mid); cC.addView(br); cC.addView(times); cC.addView(ctl)

        conts.addAll(listOf(cA, cB, cC))
        titles.addAll(listOf(tB, tC)); artists.addAll(listOf(aB, aC)); plays.addAll(listOf(pB, pC))
        ring = rg; bar = br; tElapsed = te; tRemain = trm
        conts.forEach { g.addView(it) }

        val type = if (Build.VERSION.SDK_INT >= 26) WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY else WindowManager.LayoutParams.TYPE_PHONE
        val p = WindowManager.LayoutParams(dpi(IslandCfg.A_W), dpi(IslandCfg.A_H), type,
            WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or WindowManager.LayoutParams.FLAG_NOT_TOUCH_MODAL or
                WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN, PixelFormat.TRANSLUCENT)
        p.gravity = Gravity.TOP or Gravity.CENTER_HORIZONTAL
        if (Build.VERSION.SDK_INT >= 28) p.layoutInDisplayCutoutMode = WindowManager.LayoutParams.LAYOUT_IN_DISPLAY_CUTOUT_MODE_SHORT_EDGES
        val rid = c.resources.getIdentifier("status_bar_height", "dimen", "android")
        val sb = if (rid > 0) c.resources.getDimensionPixelSize(rid) else dpi(24)
        p.y = max(dpi(4), (sb - dpi(IslandCfg.A_H)) / 2)

        var sx = 0f; var sy = 0f; var ox = 0; var oy = 0; var moved = false
        g.setOnTouchListener { _, e ->
            when (e.action) {
                MotionEvent.ACTION_DOWN -> { sx = e.rawX; sy = e.rawY; ox = p.x; oy = p.y; moved = false
                    main.removeCallbacks(collapse); go(ss, IslandCfg.PRESS_ISLAND); kick() }
                MotionEvent.ACTION_MOVE -> {
                    if (!moved && hypot(e.rawX - sx, e.rawY - sy) > dp(8)) moved = true
                    if (moved) { 
                        try { wm?.updateViewLayout(holder, p) } catch (_: Exception) {} }
                }
                MotionEvent.ACTION_UP -> { go(ss, 1f); if (!moved) setState(if (state == 0) 1 else if (state == 1) 2 else 1)
                    scheduleCollapse(); kick() }
                MotionEvent.ACTION_CANCEL -> go(ss, 1f)
            }
            true
        }
        holder = FrameLayout(c).apply { clipChildren = false
            addView(g, FrameLayout.LayoutParams(dpi(IslandCfg.A_W), dpi(IslandCfg.A_H), Gravity.TOP or Gravity.CENTER_HORIZONTAL)) }
        glass = g; lp = p
        c.registerReceiver(object : BroadcastReceiver() {
            override fun onReceive(x: Context?, i: Intent?) { kick() }
        }, IntentFilter(Intent.ACTION_SCREEN_ON))
    }

    private fun scheduleCollapse() { main.removeCallbacks(collapse); if (state == 1) main.postDelayed(collapse, IslandCfg.AUTO_COLLAPSE_MS) }

    private fun setState(n: Int) {
        if (n == state) return
        val old = state; state = n
        val hT = dp(when (n) { 0 -> IslandCfg.A_H; 1 -> IslandCfg.B_H; else -> IslandCfg.C_H })
        val wT = if (n == 0) dp(IslandCfg.A_W) else wB.toFloat()
        val rT = when (n) { 0 -> hT / 2; 1 -> dp(IslandCfg.R_B); else -> dp(IslandCfg.R_C) }
        val grow = n > old
        sw.response = if (grow) IslandCfg.RESP_LEAD else IslandCfg.RESP_LAG
        sh.response = if (grow) IslandCfg.RESP_LAG else IslandCfg.RESP_LEAD
        sr.response = IslandCfg.RESP_LAG
        go(sw, wT); go(sh, hT); go(sr, rT)
        win(max(lp?.width ?: 0, wT.toInt()), max(lp?.height ?: 0, hT.toInt()))
        swap(old, n)
        if (n == 2 && !reduce && !lowPower) shine = 0f
        scheduleCollapse(); kick()
    }

    private fun swap(old: Int, n: Int) {
        val o = conts[old]; val nw = conts[n]
        o.animate().cancel()
        val ms = IslandCfg.SWAP_MS
        o.animate().alpha(0f).scaleX(if (reduce) 1f else 0.9f).scaleY(if (reduce) 1f else 0.9f).setDuration(ms)
            .withEndAction { if (conts[state] !== o) o.visibility = View.GONE }.start()
        blurAnim(o, 0f, IslandCfg.BLUR_MAX, ms)
        nw.animate().cancel(); nw.visibility = View.VISIBLE; nw.alpha = 1f; nw.scaleX = 1f; nw.scaleY = 1f
        blurAnim(nw, IslandCfg.BLUR_MAX, 0f, 260)
        if (Build.VERSION.SDK_INT >= 31 && (reduce || lowPower)) blur(nw, 0f)
        for (i in 0 until nw.childCount) {
            val ch = nw.getChildAt(i)
            ch.animate().cancel()
            if (reduce) { ch.alpha = 0f; ch.animate().alpha(1f).setDuration(150).start(); continue }
            ch.alpha = 0f; ch.scaleX = 0.9f; ch.scaleY = 0.9f
            ch.animate().alpha(1f).scaleX(1f).scaleY(1f).setStartDelay(100L + i * IslandCfg.STAGGER_MS)
                .setDuration(260).setInterpolator(OvershootInterpolator(1.2f)).start()
        }
    }

    private fun setPlayIcon(playing: Boolean, animate: Boolean) {
        plays.forEach {
            it.setImageResource(if (playing) android.R.drawable.ic_media_pause else android.R.drawable.ic_media_play)
            if (animate && !reduce) { it.scaleX = 0.8f; it.scaleY = 0.8f
                it.animate().scaleX(1f).scaleY(1f).setDuration(250).setInterpolator(OvershootInterpolator(3f)).start() }
        }
    }

    private fun onNewSong(first: Boolean) {
        main.removeCallbacks(marquee)
        titles.forEach { it.ellipsize = TextUtils.TruncateAt.END; it.isSelected = false }
        main.postDelayed(marquee, 1500)
        if (first || reduce) return
        (titles + artists).forEach {
            it.alpha = 0f; it.translationX = dp(14)
            it.animate().alpha(1f).translationX(0f).setDuration(250).start()
        }
        sw.x += sw.x * IslandCfg.BOUNCE
        if (!lowPower) glow = 1f
        if (state == 0) setState(1) else scheduleCollapse()
    }

    fun show(c: Context, title: String, artist: String, thumb: String?, playing: Boolean, pos: Long, dur: Long) {
        main.post {
            try {
                if (!Settings.canDrawOverlays(c)) return@post
                reduce = Settings.Global.getFloat(c.contentResolver, Settings.Global.ANIMATOR_DURATION_SCALE, 1f) == 0f
                if (glass == null) build(c.applicationContext)
                val g = glass ?: return@post; val p = lp ?: return@post
                lowPower = (c.getSystemService(Context.POWER_SERVICE) as PowerManager).isPowerSaveMode
                val songChanged = title != curTitle
                curTitle = title
                this.playing = playing; posMs = pos; durMs = dur; stamp = SystemClock.elapsedRealtime()
                titles.forEach { it.text = title }; artists.forEach { it.text = artist }
                waveTarget = if (playing) 1f else 0.12f
                if (hiding) { hiding = false; hideAnim?.cancel(); g.scaleX = 1f; g.scaleY = 1f; g.alpha = 1f; blur(g, 0f) }
                if (holder?.parent == null) {
                    state = 0
                    sw.response = IslandCfg.RESP_LEAD; sh.response = IslandCfg.RESP_LAG; sr.response = IslandCfg.RESP_LAG
                    sw.x = dp(IslandCfg.A_W); sw.target = sw.x; sw.v = 0f
                    sh.x = dp(IslandCfg.A_H); sh.target = sh.x; sh.v = 0f
                    sr.x = sh.x / 2; sr.target = sr.x; sr.v = 0f
                    ss.x = if (reduce) 1f else 0.6f; ss.target = 1f; ss.v = 0f
                    p.width = sw.x.toInt(); p.height = sh.x.toInt(); lastW = 0; lastH = 0
                    conts.forEachIndexed { i, v -> v.animate().cancel(); v.visibility = if (i == 0) View.VISIBLE else View.GONE
                        v.alpha = 1f; v.scaleX = 1f; v.scaleY = 1f; blur(v, 0f)
                        for (k in 0 until v.childCount) { v.getChildAt(k).alpha = 1f; v.getChildAt(k).scaleX = 1f; v.getChildAt(k).scaleY = 1f } }
                    g.radius = sr.x; g.alpha = 0f
                    wm?.addView(holder, p)
                    setPlayIcon(playing, false)
                    onNewSong(true)
                    main.postDelayed({ if (holder?.parent != null && !hiding) setState(1) }, 450)
                } else {
                    setPlayIcon(playing, true)
                    if (songChanged) onNewSong(false)
                }
                if (thumb != null && thumb != lastThumb) {
                    lastThumb = thumb
                    Thread {
                        try {
                            val bmp = BitmapFactory.decodeStream(URL(thumb).openStream())
                            main.post { covers.forEach {
                                it.setImageBitmap(bmp)
                                if (!reduce) { it.alpha = 0f; it.scaleX = 0.95f; it.scaleY = 0.95f
                                    it.animate().alpha(1f).scaleX(1f).scaleY(1f).setDuration(300).start() } } }
                        } catch (_: Exception) {}
                    }.start()
                }
                kick()
            } catch (_: Exception) {}
        }
    }

    fun hide() {
        main.post {
            val g = glass ?: return@post
            if (holder?.parent == null || hiding) return@post
            hiding = true; main.removeCallbacks(collapse)
            hideAnim = ValueAnimator.ofFloat(0f, 1f).apply {
                duration = if (reduce) 150 else 300; interpolator = AccelerateInterpolator()
                addUpdateListener {
                    val t = it.animatedValue as Float
                    if (!reduce) { g.scaleX = 1f - 0.4f * t; g.scaleY = 1f - 0.4f * t; blur(g, 8f * t) }
                    g.alpha = 1f - t
                }
                addListener(object : AnimatorListenerAdapter() {
                    override fun onAnimationEnd(a: Animator) {
                        if (!hiding) return
                        try { wm?.removeView(holder) } catch (_: Exception) {}
                        hiding = false; active = false; blur(g, 0f)
                    }
                })
                start()
            }
        }
    }

    private fun kick() {
        if (active || holder?.parent == null || hiding) return
        active = true; last = 0L
        Choreographer.getInstance().postFrameCallback(cb)
    }

    private fun frame(ns: Long) {
        val g = glass; val p = lp; val c = appCtx
        if (g == null || p == null || c == null || holder?.parent == null) { active = false; return }
        val pm = c.getSystemService(Context.POWER_SERVICE) as PowerManager
        if (!pm.isInteractive) { active = false; return }
        lowPower = pm.isPowerSaveMode
        val dt = if (last == 0L) 0.016f else min(0.033f, (ns - last) / 1e9f); last = ns
        if (!reduce) { sw.step(dt); sh.step(dt); sr.step(dt); ss.step(dt) }
        else { ss.x = 1f }
        val w = max(dp(20), sw.x).toInt(); val h = max(dp(20), sh.x).toInt()
        if (w != lastW || h != lastH) {
            lastW = w; lastH = h; (g.layoutParams as FrameLayout.LayoutParams).let { it.width = w; it.height = h; g.layoutParams = it }
        }
        g.radius = sr.x
        if (!hiding) {
            g.pivotX = w / 2f; g.pivotY = 0f
            g.scaleX = ss.x; g.scaleY = ss.x
            g.alpha = ((ss.x - 0.6f) / 0.4f).coerceIn(0f, 1f)
        }
        if (glow > 0f) glow = max(0f, glow - dt * 1000f / IslandCfg.GLOW_MS)
        g.glow = if (lowPower || reduce) 0f else glow
        if (shine < 1f) shine = min(1f, shine + dt * 1000f / IslandCfg.SHINE_MS)
        g.shine = if (lowPower || reduce) 1f else shine
        var waveBusy = false
        for (wv in waves) {
            wv.amp += (waveTarget - wv.amp) * min(1f, dt * 10f)
            if (abs(waveTarget - wv.amp) > 0.01f) waveBusy = true
            wv.invalidate()
        }
        ring?.invalidate(); bar?.invalidate()
        val cs = (curMs() / 1000).toInt()
        if (cs != lastSec) {
            lastSec = cs
            tElapsed?.text = fmt(cs * 1000L); tRemain?.text = "-" + fmt(max(0L, durMs - cs * 1000L))
        }
        g.invalidate()
        if (sw.settled(0.5f) && sh.settled(0.5f) && !hiding) win(lastW, lastH)
        val keep = playing || waveBusy || glow > 0f || shine < 1f ||
            !(sw.settled(0.5f) && sh.settled(0.5f) && sr.settled(0.5f) && ss.settled(0.003f))
        if (keep) Choreographer.getInstance().postFrameCallback(cb) else { active = false; if (!hiding) win(lastW, lastH) }
    }
}
