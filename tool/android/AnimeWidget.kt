package id.my.ran.evelyn

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.net.Uri
import android.os.Bundle
import android.view.View
import android.widget.RemoteViews
import java.net.HttpURLConnection
import java.net.URL

private fun prefs2(c: Context) = c.getSharedPreferences("HomeWidgetPreferences", Context.MODE_PRIVATE)

private fun fetchBitmap2(url: String): Bitmap? = try {
  val conn = URL(url).openConnection() as HttpURLConnection
  conn.connectTimeout = 6000
  conn.readTimeout = 8000
  conn.setRequestProperty("User-Agent", "EVELYN/1.0")
  BitmapFactory.decodeStream(conn.inputStream)
} catch (_: Exception) { null }

/// Widget anime "lanjut nonton". Item JSON dari Dart: aw_items.
/// Tap baris membuka MainActivity dengan data URI evelyn://anime/<slug>?ep=..&pos=..
class AnimeWidgetProvider : AppWidgetProvider() {
  override fun onUpdate(ctx: Context, mgr: AppWidgetManager, ids: IntArray) {
    val p = prefs2(ctx)
    val enabled = p.getString("aw_enabled", "1") == "1"
    for (id in ids) {
      val opts: Bundle = mgr.getAppWidgetOptions(id)
      val wdp = opts.getInt(AppWidgetManager.OPTION_APPWIDGET_MAX_WIDTH, 320)
      val single = wdp < 300
      val views = if (single) RemoteViews(ctx.packageName, R.layout.anime_widget_single)
                  else RemoteViews(ctx.packageName, R.layout.anime_widget)
      if (!enabled) {
        views.removeAllViews(R.id.listHost)
        views.setViewVisibility(R.id.tvEmpty, View.VISIBLE)
        views.setTextViewText(R.id.tvEmpty, "Widget dinonaktifkan di Settings")
        mgr.updateAppWidget(id, views)
        continue
      }
      val items: MutableList<Map<String, String>> = mutableListOf()
      try {
        val arr = org.json.JSONArray(p.getString("aw_items", "[]") ?: "[]")
        val max = (p.getString("aw_max", "4") ?: "4").toInt().coerceIn(1, 4)
        for (i in 0 until arr.length().coerceAtMost(max)) {
          val o = arr.getJSONObject(i)
          items.add(mapOf(
            "slug" to o.optString("slug"), "title" to o.optString("title"),
            "cover" to o.optString("cover"), "ep" to o.optString("ep"),
            "left" to o.optString("left"), "prog" to o.optString("prog", "0"),
            "line" to o.optString("line")))
        }
      } catch (_: Exception) {}
      if (single) {
        if (items.isEmpty()) {
          views.setViewVisibility(R.id.singleHost, View.GONE)
          views.setTextViewText(R.id.tvEmpty, "Tonton anime dulu di EVELYN")
        } else {
          views.setViewVisibility(R.id.singleHost, View.VISIBLE)
          views.setViewVisibility(R.id.tvEmpty, View.GONE)
          fill(ctx, mgr, views, items[0], -1)
        }
        mgr.updateAppWidget(id, views)
      } else {
        views.removeAllViews(R.id.listHost)
        views.setViewVisibility(R.id.tvEmpty, if (items.isEmpty()) View.VISIBLE else View.GONE)
        for ((i, it) in items.withIndex()) {
          val row = RemoteViews(ctx.packageName, R.layout.anime_widget_row)
          fill(ctx, mgr, row, it, i)
          views.addView(R.id.listHost, row)
        }
        mgr.updateAppWidget(id, views)
      }
      // thumbnail async
      if (items.isNotEmpty()) {
        val res = goAsync()
        Thread {
          try {
            for ((i, it) in items.withIndex()) {
              val url = it["cover"] ?: continue
              if (!url.startsWith("http")) continue
              val bmp = fetchBitmap2(url) ?: continue
              val rid = if (single) R.id.imgThumbA else R.id.imgThumbA
              if (single && i > 0) break
              views.setImageViewBitmap(rid, bmp)
              mgr.updateAppWidget(id, views)
            }
          } finally { res.finish() }
        }.start()
      }
    }
  }

  private fun fill(ctx: Context, mgr: AppWidgetManager, v: RemoteViews, it: Map<String, String>, idx: Int) {
    v.setTextViewText(R.id.tvTitleA2, it["title"] ?: "")
    v.setTextViewText(R.id.tvEpA, it["line"] ?: "")
    v.setTextViewText(R.id.tvLeftA, it["left"] ?: "")
    val prog = (it["prog"] ?: "0").toIntOrNull() ?: 0
    v.setProgressBar(R.id.barRowA, 1000, prog.coerceIn(0, 1000), false)
    val uri = Uri.parse("evelyn://anime/${it["slug"]}?ep=${Uri.encode(it["ep"] ?: "")}")
    val pi = PendingIntent.getActivity(ctx,
      100 + (if (idx < 0) 0 else idx),
      Intent(ctx, MainActivity::class.java).setData(uri)
        .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP),
      PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
    v.setOnClickPendingIntent(R.id.imgThumbA, pi)
    v.setOnClickPendingIntent(R.id.tvTitleA2, pi)
  }
}
