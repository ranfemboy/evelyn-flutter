package id.my.ran.evelyn

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Canvas
import android.graphics.LinearGradient
import android.graphics.Paint
import android.graphics.Shader
import android.graphics.Typeface
import android.net.Uri
import android.os.Bundle
import android.view.View
import android.widget.RemoteViews
import java.net.HttpURLConnection
import java.net.URL

private fun prefs(c: Context) = c.getSharedPreferences("HomeWidgetPreferences", Context.MODE_PRIVATE)

/// Safe getters: nilai bisa tersimpan sebagai String (hasil restore dari Dart),
/// getBoolean/getInt biasa melempar ClassCastException dan membuat widget mati.
private fun b(p: android.content.SharedPreferences, k: String, d: Boolean): Boolean {
  val v = p.all[k] ?: return d
  return when (v) { is Boolean -> v; is String -> v == "1" || v == "true"; else -> d }
}
private fun i(p: android.content.SharedPreferences, k: String, d: Int): Int {
  val v = p.all[k] ?: return d
  return when (v) { is Int -> v; is Long -> v.toInt(); is String -> v.toIntOrNull() ?: d; else -> d }
}

private fun fetchBitmap(url: String): Bitmap? = try {
  val conn = URL(url).openConnection() as HttpURLConnection
  conn.connectTimeout = 6000
  conn.readTimeout = 8000
  conn.setRequestProperty("User-Agent", "EVELYN/1.0")
  BitmapFactory.decodeStream(conn.inputStream)
} catch (_: Exception) { null }

/// Widget musik EVELYN. Data di-push dari Dart via home_widget plugin
/// (SharedPreferences "HomeWidgetPreferences"). Tombol kirim cmd ke MainActivity,
/// yang meneruskannya ke isolate Flutter untuk mengontrol player asli.
class MusicWidgetProvider : AppWidgetProvider() {
  companion object {
    const val PREFS = "HomeWidgetPreferences"
    fun push(ctx: Context) {
      val mgr = AppWidgetManager.getInstance(ctx)
      val ids = mgr.getAppWidgetIds(ComponentName(ctx, MusicWidgetProvider::class.java))
      if (ids.isNotEmpty()) {
        val w = MusicWidgetProvider()
        w.onUpdate(ctx, mgr, ids)
      }
    }
    fun pushAnime(ctx: Context) {
      val mgr = AppWidgetManager.getInstance(ctx)
      val ids = mgr.getAppWidgetIds(ComponentName(ctx, AnimeWidgetProvider::class.java))
      if (ids.isNotEmpty()) {
        val w = AnimeWidgetProvider()
        w.onUpdate(ctx, mgr, ids)
      }
    }
  }

  private fun cmdPi(ctx: Context, cmd: String, req: Int): PendingIntent {
    val i = Intent(ctx, MainActivity::class.java)
      .putExtra("widget_cmd", cmd)
      .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP)
    return PendingIntent.getActivity(ctx, req, i,
      PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
  }

  private fun font(ctx: Context, name: String?): Typeface? = try {
    when (name) {
      "pacifico" -> Typeface.createFromAsset(ctx.assets, "flutter_assets/fonts/Pacifico-Regular.ttf")
      "lobster" -> Typeface.createFromAsset(ctx.assets, "flutter_assets/fonts/Lobster-Regular.ttf")
      "playfair" -> Typeface.createFromAsset(ctx.assets, "flutter_assets/fonts/PlayfairDisplay.ttf")
      "roboto" -> Typeface.createFromAsset(ctx.assets, "flutter_assets/fonts/Roboto.ttf")
      else -> null
    }
  } catch (_: Exception) { null }

  private fun decode(path: String?): Bitmap? = try {
    (if (path != null && path.isNotEmpty()) BitmapFactory.decodeFile(path) else null)
  } catch (_: Exception) { null }

  override fun onUpdate(ctx: Context, mgr: AppWidgetManager, ids: IntArray) {
    val p = prefs(ctx)
    val aesthetic = p.getString("mw_theme", "minimal") == "aesthetic"
    for (id in ids) {
      try {
        updateOne(ctx, mgr, id, p, aesthetic, mgr.getAppWidgetOptions(id))
      } catch (_: Exception) {
        // jangan biarkan satu kegagalan prefs/layout mematikan widget lain
      }
    }
  }

  override fun onAppWidgetOptionsChanged(ctx: Context, mgr: AppWidgetManager,
      id: Int, newOpts: Bundle) {
    val p = prefs(ctx)
    val aesthetic = p.getString("mw_theme", "minimal") == "aesthetic"
    try {
      updateOne(ctx, mgr, id, p, aesthetic, newOpts)
    } catch (_: Exception) {}
  }

  private fun updateOne(ctx: Context, mgr: AppWidgetManager, id: Int,
                        p: android.content.SharedPreferences, aesthetic: Boolean,
                        opts: Bundle) {
      // lebar dp (min dari max/min yang diberi launcher) -> pilih layout responsive
      val wMax = opts.getInt(AppWidgetManager.OPTION_APPWIDGET_MAX_WIDTH, 320)
      val wMin = opts.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH, 320)
      val w = listOf(wMax, wMin).filter { it > 0 }.minOrNull() ?: wMax
      val h = opts.getInt(AppWidgetManager.OPTION_APPWIDGET_MAX_HEIGHT, 160).coerceAtLeast(110)
      val small = w in 1..149
      val views = when {
        small -> RemoteViews(ctx.packageName, R.layout.music_widget_small)
        aesthetic -> RemoteViews(ctx.packageName, R.layout.music_widget_aesthetic)
        w < 260 -> RemoteViews(ctx.packageName, R.layout.music_widget)
        else -> RemoteViews(ctx.packageName, R.layout.music_widget_large)
      }
      if (small) {
        if (aesthetic) {
          val ga = i(p, "mw_grad_a", 0xFF21A366.toInt())
          val gb = i(p, "mw_grad_b", 0xFF0B0B0D.toInt())
          val col = if (p.getString("mw_bg_mode", "solid") == "gradient") null
                    else i(p, "mw_bg_color", 0xFFF7F7F8.toInt())
          val bmp = Bitmap.createBitmap(w.coerceAtLeast(120), h,
            Bitmap.Config.ARGB_8888)
          val cv = Canvas(bmp)
          val pt = Paint()
          if (col != null) { pt.color = col; cv.drawRect(0f, 0f, bmp.width.toFloat(), bmp.height.toFloat(), pt) }
          else { pt.shader = LinearGradient(0f, 0f, bmp.width.toFloat(), bmp.height.toFloat(), ga, gb, Shader.TileMode.CLAMP); cv.drawRect(0f, 0f, bmp.width.toFloat(), bmp.height.toFloat(), pt) }
          views.setImageViewBitmap(R.id.imgBgS, bmp)
        } else {
          views.setViewVisibility(R.id.imgBgS, View.GONE)
        }
        views.setImageViewResource(R.id.imgCover, R.drawable.w_ic_image)
        views.setProgressBar(R.id.barProgress, 1000,
          i(p, "mw_pos", 0).coerceIn(0, 1000), false)
        views.setImageViewResource(R.id.btnPlay,
          if (b(p, "mw_playing", false)) R.drawable.w_pause else R.drawable.w_play)
        views.setOnClickPendingIntent(R.id.btnPlay, cmdPi(ctx, "toggle", 1))
        mgr.updateAppWidget(id, views)
        fetchCoverAsync(ctx, mgr, id, views, p, false)
        return
      }
      // medium/large: strip Aesthetic hanya tampil di ukuran besar
      if (aesthetic) {
        views.setViewVisibility(R.id.stripRow,
          if (w >= 280) View.VISIBLE else View.GONE)
      }
      // ---- teks & state real ----
      if (aesthetic) {
        views.setTextViewText(R.id.tvTitleA, p.getString("mw_title_txt", "stay tune") ?: "stay tune")
        views.setTextViewText(R.id.tvSubA, p.getString("mw_sub_txt", "") ?: "")
        val tf = font(ctx, p.getString("mw_font", "pacifico"))
        if (tf != null) {
          // setTextViewTypeface tidak ada di semua level API — panggil via reflection, diam kalau tak ada.
          try {
            RemoteViews::class.java.getMethod("setTextViewTypeface",
              Int::class.javaPrimitiveType, Typeface::class.java)
              .invoke(views, R.id.tvTitleA, tf)
          } catch (_: Exception) {}
        }
        views.setTextViewText(R.id.tvSongA,
          p.getString("mw_song", "")?.takeIf { it.isNotEmpty() } ?: "Belum ada musik")
        val hideIcon = b(p, "mw_icon_hide", false)
        views.setViewVisibility(R.id.imgIcon, if (hideIcon) View.GONE else View.VISIBLE)
        val icon = decode(p.getString("mw_icon_path", null))
        if (icon != null) views.setImageViewBitmap(R.id.imgIcon, icon)
        val thumb = decode(p.getString("mw_thumb", null))
        if (thumb != null) views.setImageViewBitmap(R.id.imgThumb, thumb)
        for (i in 0..3) {
          val sid = intArrayOf(R.id.imgStrip0, R.id.imgStrip1, R.id.imgStrip2, R.id.imgStrip3)[i]
          val bmp = decode(p.getString("mw_strip$i", null))
          if (bmp != null) views.setImageViewBitmap(sid, bmp)
        }
        // background: solid atau gradient
        when (p.getString("mw_bg_mode", "solid")) {
          "gradient" -> {
            val a = i(p, "mw_grad_a", 0xFF21A366.toInt())
            val b = i(p, "mw_grad_b", 0xFF0B0B0D.toInt())
            val bmp = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
            val cv = Canvas(bmp)
            val pt = Paint()
            pt.shader = LinearGradient(0f, 0f, w.toFloat(), h.toFloat(), a, b, Shader.TileMode.CLAMP)
            cv.drawRect(0f, 0f, w.toFloat(), h.toFloat(), pt)
            views.setImageViewBitmap(R.id.imgBg, bmp)
            views.setInt(R.id.tvTitleA, "setTextColor", 0xFFFFFFFF.toInt())
          }
          else -> {
            val col = i(p, "mw_bg_color", 0xFFF7F7F8.toInt())
            val bmp = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
            val cv = Canvas(bmp)
            val pt = Paint()
            pt.color = col
            cv.drawRect(0f, 0f, w.toFloat(), h.toFloat(), pt)
            views.setImageViewBitmap(R.id.imgBg, bmp)
            val dark = ((col shr 16 and 0xFF) * 299 + ((col shr 8) and 0xFF) * 587 + (col and 0xFF) * 114) / 1000 < 128
            views.setInt(R.id.tvTitleA, "setTextColor", if (dark) 0xFFFFFFFF.toInt() else 0xFF17171A.toInt())
          }
        }
        views.setProgressBar(R.id.barProgressA, 1000,
          i(p, "mw_pos", 0).coerceIn(0, 1000), false)
      } else {
        views.setTextViewText(R.id.tvTitle, p.getString("mw_title", "") ?: "")
        views.setTextViewText(R.id.tvArtist, p.getString("mw_artist", "") ?: "")
        views.setProgressBar(R.id.barProgress, 1000,
          i(p, "mw_pos", 0).coerceIn(0, 1000), false)
        views.setImageViewResource(R.id.imgCover, R.drawable.w_ic_image)
      }
      // tombol: play/pause + next/prev
      val playing = b(p, "mw_playing", false)
      views.setImageViewResource(if (aesthetic) R.id.btnPlay else R.id.btnPlay,
        if (playing) R.drawable.w_pause else R.drawable.w_play)
      views.setOnClickPendingIntent(R.id.btnPlay, cmdPi(ctx, "toggle", 1))
      views.setOnClickPendingIntent(if (aesthetic) R.id.btnNext else R.id.btnNext, cmdPi(ctx, "next", 2))
      views.setOnClickPendingIntent(if (aesthetic) R.id.btnPrev else R.id.btnPrev, cmdPi(ctx, "prev", 3))
      mgr.updateAppWidget(id, views)
      // album art async (URL) / file lokal — update parsial setelah bitmap siap
      fetchCoverAsync(ctx, mgr, id, views, p, aesthetic)
  }

  private fun fetchCoverAsync(ctx: Context, mgr: AppWidgetManager, id: Int,
                              views: RemoteViews, p: android.content.SharedPreferences,
                              aesthetic: Boolean) {
      val cover = if (!aesthetic && b(p, "mw_auto_cover", true)) p.getString("mw_cover", null)
                  else p.getString("mw_cover_override", null)
      if (cover == null || cover.isEmpty()) {
        // placeholder halus: ikon gambar outline di kotak translucent
        if (!aesthetic) views.setImageViewResource(R.id.imgCover, R.drawable.w_ic_image)
        mgr.updateAppWidget(id, views)
        return
      }
      val res = goAsync()
      Thread {
        try {
          val bmp = if (cover.startsWith("http")) fetchBitmap(cover) else decode(cover)
          if (bmp != null) {
            if (!aesthetic) views.setImageViewBitmap(R.id.imgCover, bmp)
            mgr.updateAppWidget(id, views)
          }
        } finally { res.finish() }
      }.start()
  }

  override fun onReceive(ctx: Context, intent: Intent) {
    super.onReceive(ctx, intent)
    // cmd dari Dart (update paksa) — tidak dipakai langsung; tombol lewat Activity.
    if (intent.action == "id.my.ran.evelyn.WIDGET_REFRESH") {
      push(ctx)
    }
  }
}
