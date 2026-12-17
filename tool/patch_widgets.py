"""Patch android/ hasil flutter create: tambah res untuk 2 home screen widget
(musik + anime), daftarkan receiver di AndroidManifest.
Dipanggil CI setelah patch_manifest.py. Idempotent (skip kalau sudah ada)."""
import os, re

os.makedirs('android/app/src/main/res/layout', exist_ok=True)
os.makedirs('android/app/src/main/res/drawable', exist_ok=True)
os.makedirs('android/app/src/main/res/xml', exist_ok=True)

def w(p, s):
    if not os.path.exists(p):
        open(p, 'w').write(s)
        print('tulis', p)

# ---------- drawable ----------
w('android/app/src/main/res/drawable/w_bg_music.xml', '''<?xml version="1.0" encoding="utf-8"?>
<shape xmlns:android="http://schemas.android.com/apk/res/android">
  <solid android:color="#F7F7F8"/>
  <corners android:radius="32dp"/>
</shape>''')

w('android/app/src/main/res/drawable/w_bg_dark.xml', '''<?xml version="1.0" encoding="utf-8"?>
<shape xmlns:android="http://schemas.android.com/apk/res/android">
  <solid android:color="#0C0C0E"/>
  <corners android:radius="22dp"/>
</shape>''')

w('android/app/src/main/res/drawable/w_cover_bg.xml', '''<?xml version="1.0" encoding="utf-8"?>
<shape xmlns:android="http://schemas.android.com/apk/res/android">
  <solid android:color="#E8E8EA"/>
  <corners android:radius="16dp"/>
</shape>''')

w('android/app/src/main/res/drawable/w_round_dark.xml', '''<?xml version="1.0" encoding="utf-8"?>
<shape xmlns:android="http://schemas.android.com/apk/res/android">
  <solid android:color="#1A1A1D"/>
  <corners android:radius="12dp"/>
</shape>''')

w('android/app/src/main/res/drawable/w_round_soft.xml', '''<?xml version="1.0" encoding="utf-8"?>
<shape xmlns:android="http://schemas.android.com/apk/res/android">
  <solid android:color="#ECECEF"/>
  <corners android:radius="14dp"/>
</shape>''')

w('android/app/src/main/res/drawable/w_progress.xml', '''<?xml version="1.0" encoding="utf-8"?>
<layer-list xmlns:android="http://schemas.android.com/apk/res/android">
  <item android:id="@android:id/background">
    <shape><corners android:radius="5dp"/><solid android:color="#E3E3E6"/></shape>
  </item>
  <item android:id="@android:id/progress">
    <clip><shape><corners android:radius="5dp"/><solid android:color="#17171A"/></shape></clip>
  </item>
</layer-list>''')

w('android/app/src/main/res/drawable/w_progress_dark.xml', '''<?xml version="1.0" encoding="utf-8"?>
<layer-list xmlns:android="http://schemas.android.com/apk/res/android">
  <item android:id="@android:id/background">
    <shape><corners android:radius="2dp"/><solid android:color="#2E2E33"/></shape>
  </item>
  <item android:id="@android:id/progress">
    <clip><shape><corners android:radius="2dp"/><solid android:color="#FFFFFF"/></shape></clip>
  </item>
</layer-list>''')

w('android/app/src/main/res/drawable/w_overlay_dark.xml', '''<?xml version="1.0" encoding="utf-8"?>
<shape xmlns:android="http://schemas.android.com/apk/res/android">
  <solid android:color="#CC0A0A0C"/>
  <corners android:radius="4dp"/>
</shape>''')

def icon(name, path, color='#17171A'):
    w(f'android/app/src/main/res/drawable/{name}.xml', f'''<?xml version="1.0" encoding="utf-8"?>
<vector xmlns:android="http://schemas.android.com/apk/res/android"
  android:width="24dp" android:height="24dp"
  android:viewportWidth="24" android:viewportHeight="24">
  <path android:fillColor="{color}" android:pathData="{path}"/>
</vector>''')

icon('w_play', 'M8,5 L19,12 L8,19 Z')
icon('w_pause', 'M7,5 L10,5 L10,19 L7,19 Z M14,5 L17,5 L17,19 L14,19 Z')
icon('w_prev', 'M11,12 L19,6 L19,18 Z M4,6 L11,12 L4,18 Z')
icon('w_next', 'M5,6 L13,12 L5,18 Z M13,6 L20,12 L13,18 Z', color='#0B0B0D')
icon('w_eq', 'M4,10 L6,10 L6,17 L4,17 Z M9,6 L11,6 L11,17 L9,17 Z M14,12 L16,12 L16,17 L14,17 Z M19,8 L21,8 L21,17 L19,17 Z', color='#8A8A90')
icon('w_logo', 'M12,3 A9,9 0 1,0 12,21 A9,9 0 1,0 12,3 M10,8.5 L16,12 L10,15.5 Z', color='#EDEDEF')
icon('w_heart', 'M12,20 L4.5,12.5 A4.2,4.2 0 0,1 12,7 A4.2,4.2 0 0,1 19.5,12.5 Z', color='#BFBFC6')
icon('w_speaker', 'M4,9 L8,9 L13,5 L13,19 L8,15 L4,15 Z M16,9 A4,4 0 0,1 16,15', color='#8A8A90')

# ---------- drawable tambahan (iOS-style polish) ----------
w('android/app/src/main/res/drawable/w_cover_ph.xml', '''<?xml version="1.0" encoding="utf-8"?>
<shape xmlns:android="http://schemas.android.com/apk/res/android">
  <solid android:color="#2A9E9EA6"/>
  <corners android:radius="22dp"/>
</shape>''')
w('android/app/src/main/res/drawable/w_btn_bg.xml', '''<?xml version="1.0" encoding="utf-8"?>
<ripple xmlns:android="http://schemas.android.com/apk/res/android"
  android:color="#3317171A">
  <item>
    <shape android:shape="oval">
      <solid android:color="#00000000"/>
    </shape>
  </item>
</ripple>''')
w('android/app/src/main/res/drawable/w_ic_image.xml', '''<vector xmlns:android="http://schemas.android.com/apk/res/android"
  android:width="24dp" android:height="24dp"
  android:viewportWidth="24" android:viewportHeight="24">
  <path android:fillColor="#66FFFFFF" android:pathData="M21,19V5c0,-1.1 -0.9,-2 -2,-2H5c-1.1,0 -2,0.9 -2,2v14c0,1.1 0.9,2 2,2h14c1.1,0 2,-0.9 2,-2zM8.5,13.5l2.5,3.01L14.5,12l4.5,6H5l3.5,-4.5z"/>
</vector>''')

# ---------- layout musik (Desain A minimal) ----------
w('android/app/src/main/res/layout/music_widget.xml', '''<?xml version="1.0" encoding="utf-8"?>
<LinearLayout xmlns:android="http://schemas.android.com/apk/res/android"
  android:layout_width="match_parent" android:layout_height="match_parent"
  android:orientation="vertical" android:padding="20dp"
  android:background="@drawable/w_bg_music">
  <LinearLayout android:layout_width="match_parent" android:layout_height="wrap_content"
    android:orientation="horizontal" android:gravity="center_vertical">
    <FrameLayout android:layout_width="64dp" android:layout_height="64dp"
      android:background="@drawable/w_cover_ph">
      <ImageView android:id="@+id/imgCover" android:layout_width="match_parent"
        android:layout_height="match_parent" android:scaleType="centerCrop"
        android:src="@drawable/w_ic_image" android:padding="14dp"/>
    </FrameLayout>
    <Space android:layout_width="0dp" android:layout_height="1dp" android:layout_weight="1"/>
    <ImageView android:layout_width="26dp" android:layout_height="26dp"
      android:src="@drawable/w_eq" android:layout_marginEnd="4dp" android:alpha="0.55"/>
  </LinearLayout>
  <ProgressBar android:id="@+id/barProgress" style="?android:attr/progressBarStyleHorizontal"
    android:layout_width="match_parent" android:layout_height="7dp"
    android:layout_marginTop="16dp" android:progressDrawable="@drawable/w_progress"
    android:max="1000" android:progress="0"/>
  <LinearLayout android:layout_width="match_parent" android:layout_height="wrap_content"
    android:orientation="horizontal" android:gravity="center" android:layout_marginTop="10dp">
    <ImageButton android:id="@+id/btnPrev" android:layout_width="50dp" android:layout_height="50dp"
      android:src="@drawable/w_prev" android:background="@drawable/w_btn_bg"
      android:scaleType="centerInside" android:contentDescription="prev"/>
    <ImageButton android:id="@+id/btnPlay" android:layout_width="62dp" android:layout_height="62dp"
      android:src="@drawable/w_pause" android:background="@drawable/w_btn_bg"
      android:scaleType="centerInside" android:contentDescription="play"/>
    <ImageButton android:id="@+id/btnNext" android:layout_width="50dp" android:layout_height="50dp"
      android:src="@drawable/w_next" android:background="@drawable/w_btn_bg"
      android:scaleType="centerInside" android:contentDescription="next"/>
  </LinearLayout>
  <TextView android:id="@+id/tvTitle" android:layout_width="match_parent" android:layout_height="wrap_content"
    android:textColor="#17171A" android:textSize="13sp" android:textStyle="bold" android:maxLines="1"
    android:ellipsize="end" android:layout_marginTop="8dp" android:text=""/>
  <TextView android:id="@+id/tvArtist" android:layout_width="match_parent" android:layout_height="wrap_content"
    android:textColor="#8A8A90" android:textSize="11sp" android:maxLines="1" android:ellipsize="end" android:text=""/>
</LinearLayout>''')

# ---------- layout musik SMALL (cover kecil + play/pause + progress tipis) ----------
w('android/app/src/main/res/layout/music_widget_small.xml', '''<?xml version="1.0" encoding="utf-8"?>
<FrameLayout xmlns:android="http://schemas.android.com/apk/res/android"
  android:layout_width="match_parent" android:layout_height="match_parent"
  android:background="@drawable/w_bg_music">
  <ImageView android:id="@+id/imgBgS" android:layout_width="match_parent"
    android:layout_height="match_parent" android:scaleType="centerCrop"/>
  <LinearLayout android:layout_width="match_parent" android:layout_height="match_parent"
    android:orientation="horizontal" android:gravity="center_vertical"
    android:padding="10dp">
    <FrameLayout android:layout_width="44dp" android:layout_height="44dp"
      android:background="@drawable/w_cover_ph">
      <ImageView android:id="@+id/imgCover" android:layout_width="match_parent"
        android:layout_height="match_parent" android:scaleType="centerCrop"
        android:src="@drawable/w_ic_image" android:padding="10dp"/>
    </FrameLayout>
    <LinearLayout android:layout_width="0dp" android:layout_height="wrap_content"
      android:layout_weight="1" android:orientation="vertical"
      android:layout_marginStart="10dp">
      <ProgressBar android:id="@+id/barProgress" style="?android:attr/progressBarStyleHorizontal"
        android:layout_width="match_parent" android:layout_height="5dp"
        android:progressDrawable="@drawable/w_progress" android:max="1000" android:progress="0"/>
    </LinearLayout>
    <ImageButton android:id="@+id/btnPlay" android:layout_width="44dp" android:layout_height="44dp"
      android:src="@drawable/w_pause" android:background="@drawable/w_btn_bg"
      android:scaleType="centerInside" android:contentDescription="play"/>
  </LinearLayout>
</FrameLayout>''')

# ---------- layout musik LARGE (semua elemen + artist detail) ----------
w('android/app/src/main/res/layout/music_widget_large.xml', '''<?xml version="1.0" encoding="utf-8"?>
<LinearLayout xmlns:android="http://schemas.android.com/apk/res/android"
  android:layout_width="match_parent" android:layout_height="match_parent"
  android:orientation="vertical" android:padding="24dp"
  android:background="@drawable/w_bg_music">
  <LinearLayout android:layout_width="match_parent" android:layout_height="wrap_content"
    android:orientation="horizontal" android:gravity="center_vertical">
    <FrameLayout android:layout_width="92dp" android:layout_height="92dp"
      android:background="@drawable/w_cover_ph">
      <ImageView android:id="@+id/imgCover" android:layout_width="match_parent"
        android:layout_height="match_parent" android:scaleType="centerCrop"
        android:src="@drawable/w_ic_image" android:padding="20dp"/>
    </FrameLayout>
    <LinearLayout android:layout_width="0dp" android:layout_height="wrap_content"
      android:layout_weight="1" android:orientation="vertical" android:layout_marginStart="14dp">
      <TextView android:id="@+id/tvTitle" android:layout_width="match_parent"
        android:layout_height="wrap_content" android:textColor="#17171A" android:textSize="18sp"
        android:textStyle="bold" android:maxLines="2" android:ellipsize="end" android:text=""/>
      <TextView android:id="@+id/tvArtist" android:layout_width="match_parent"
        android:layout_height="wrap_content" android:textColor="#8A8A90" android:textSize="13sp"
        android:maxLines="1" android:ellipsize="end" android:layout_marginTop="4dp" android:text=""/>
    </LinearLayout>
    <ImageView android:layout_width="28dp" android:layout_height="28dp"
      android:src="@drawable/w_eq" android:alpha="0.55"/>
  </LinearLayout>
  <ProgressBar android:id="@+id/barProgress" style="?android:attr/progressBarStyleHorizontal"
    android:layout_width="match_parent" android:layout_height="8dp"
    android:layout_marginTop="18dp" android:progressDrawable="@drawable/w_progress"
    android:max="1000" android:progress="0"/>
  <LinearLayout android:layout_width="match_parent" android:layout_height="wrap_content"
    android:orientation="horizontal" android:gravity="center" android:layout_marginTop="12dp">
    <ImageButton android:id="@+id/btnPrev" android:layout_width="54dp" android:layout_height="54dp"
      android:src="@drawable/w_prev" android:background="@drawable/w_btn_bg"
      android:scaleType="centerInside" android:contentDescription="prev"/>
    <ImageButton android:id="@+id/btnPlay" android:layout_width="66dp" android:layout_height="66dp"
      android:src="@drawable/w_pause" android:background="@drawable/w_btn_bg"
      android:scaleType="centerInside" android:contentDescription="play"/>
    <ImageButton android:id="@+id/btnNext" android:layout_width="54dp" android:layout_height="54dp"
      android:src="@drawable/w_next" android:background="@drawable/w_btn_bg"
      android:scaleType="centerInside" android:contentDescription="next"/>
  </LinearLayout>
</LinearLayout>''')

# ---------- layout musik (Aesthetic) ----------
w('android/app/src/main/res/layout/music_widget_aesthetic.xml', '''<?xml version="1.0" encoding="utf-8"?>
<FrameLayout xmlns:android="http://schemas.android.com/apk/res/android"
  android:layout_width="match_parent" android:layout_height="match_parent">
  <ImageView android:id="@+id/imgBg" android:layout_width="match_parent"
    android:layout_height="match_parent" android:scaleType="centerCrop"/>
  <LinearLayout android:layout_width="match_parent" android:layout_height="match_parent"
    android:orientation="vertical" android:padding="18dp">
    <LinearLayout android:layout_width="match_parent" android:layout_height="wrap_content"
      android:orientation="horizontal" android:gravity="center_vertical">
      <FrameLayout android:layout_width="56dp" android:layout_height="56dp"
        android:background="@drawable/w_cover_ph">
        <ImageView android:id="@+id/imgThumb" android:layout_width="match_parent"
          android:layout_height="match_parent" android:scaleType="centerCrop"/>
      </FrameLayout>
      <LinearLayout android:layout_width="0dp" android:layout_height="wrap_content"
        android:layout_weight="1" android:orientation="vertical" android:layout_marginStart="10dp">
        <TextView android:id="@+id/tvTitleA" android:layout_width="match_parent"
          android:layout_height="wrap_content" android:textSize="20sp" android:textStyle="italic"
          android:maxLines="1" android:ellipsize="end" android:textColor="#17171A" android:text="stay tune"/>
        <TextView android:id="@+id/tvSubA" android:layout_width="match_parent"
          android:layout_height="wrap_content" android:textSize="12sp" android:maxLines="1"
          android:ellipsize="end" android:textColor="#6E6E74" android:text=""/>
      </LinearLayout>
      <FrameLayout android:layout_width="42dp" android:layout_height="42dp"
        android:background="@drawable/w_round_soft">
        <ImageView android:id="@+id/imgIcon" android:layout_width="match_parent"
          android:layout_height="match_parent" android:scaleType="centerCrop" android:visibility="gone"/>
      </FrameLayout>
    </LinearLayout>
    <TextView android:id="@+id/tvSongA" android:layout_width="match_parent" android:layout_height="wrap_content"
      android:textSize="11sp" android:textColor="#6E6E74" android:maxLines="1"
      android:ellipsize="end" android:layout_marginTop="6dp" android:text=""/>
    <LinearLayout android:id="@+id/stripRow" android:layout_width="match_parent" android:layout_height="wrap_content"
      android:orientation="horizontal" android:layout_marginTop="10dp">
      <ImageView android:id="@+id/imgStrip0" android:layout_width="0dp" android:layout_height="52dp"
        android:layout_weight="1" android:scaleType="centerCrop" android:layout_marginEnd="6dp"/>
      <ImageView android:id="@+id/imgStrip1" android:layout_width="0dp" android:layout_height="52dp"
        android:layout_weight="1" android:scaleType="centerCrop" android:layout_marginEnd="6dp"/>
      <ImageView android:id="@+id/imgStrip2" android:layout_width="0dp" android:layout_height="52dp"
        android:layout_weight="1" android:scaleType="centerCrop" android:layout_marginEnd="6dp"/>
      <ImageView android:id="@+id/imgStrip3" android:layout_width="0dp" android:layout_height="52dp"
        android:layout_weight="1" android:scaleType="centerCrop"/>
    </LinearLayout>
    <ProgressBar android:id="@+id/barProgressA" style="?android:attr/progressBarStyleHorizontal"
      android:layout_width="match_parent" android:layout_height="6dp"
      android:layout_marginTop="12dp" android:progressDrawable="@drawable/w_progress"
      android:max="1000" android:progress="0"/>
    <LinearLayout android:layout_width="match_parent" android:layout_height="wrap_content"
      android:orientation="horizontal" android:gravity="center" android:layout_marginTop="6dp">
      <ImageButton android:id="@+id/btnPrev" android:layout_width="46dp" android:layout_height="46dp"
        android:src="@drawable/w_prev" android:background="@drawable/w_btn_bg"
        android:scaleType="centerInside" android:contentDescription="prev"/>
      <ImageButton android:id="@+id/btnPlay" android:layout_width="52dp" android:layout_height="52dp"
        android:src="@drawable/w_pause" android:background="@drawable/w_btn_bg"
        android:scaleType="centerInside" android:contentDescription="play"/>
      <ImageButton android:id="@+id/btnNext" android:layout_width="46dp" android:layout_height="46dp"
        android:src="@drawable/w_next" android:background="@drawable/w_btn_bg"
        android:scaleType="centerInside" android:contentDescription="next"/>
    </LinearLayout>
  </LinearLayout>
</FrameLayout>''')

# ---------- widget anime ----------
w('android/app/src/main/res/layout/anime_widget_row.xml', '''<?xml version="1.0" encoding="utf-8"?>
<LinearLayout xmlns:android="http://schemas.android.com/apk/res/android"
  android:layout_width="match_parent" android:layout_height="wrap_content"
  android:orientation="horizontal" android:gravity="center_vertical" android:paddingVertical="5dp">
  <FrameLayout android:layout_width="92dp" android:layout_height="52dp"
    android:background="@drawable/w_round_dark">
    <ImageView android:id="@+id/imgThumbA" android:layout_width="match_parent"
      android:layout_height="match_parent" android:scaleType="centerCrop"/>
    <ProgressBar android:id="@+id/barRowA" style="?android:attr/progressBarStyleHorizontal"
      android:layout_width="match_parent" android:layout_height="4dp"
      android:layout_gravity="bottom" android:progressDrawable="@drawable/w_progress_dark"
      android:max="1000" android:progress="0"/>
    <TextView android:id="@+id/tvLeftA" android:layout_width="wrap_content"
      android:layout_height="wrap_content" android:layout_gravity="bottom|end"
      android:background="@drawable/w_overlay_dark" android:textColor="#F2F2F4"
      android:textSize="9sp" android:paddingHorizontal="4dp" android:paddingVertical="1dp" android:text=""/>
  </FrameLayout>
  <LinearLayout android:layout_width="0dp" android:layout_height="wrap_content"
    android:layout_weight="1" android:orientation="vertical" android:layout_marginStart="10dp">
    <TextView android:id="@+id/tvTitleA2" android:layout_width="match_parent"
      android:layout_height="wrap_content" android:textColor="#FFFFFF" android:textSize="13sp"
      android:textStyle="bold" android:maxLines="1" android:ellipsize="end" android:text=""/>
    <TextView android:id="@+id/tvEpA" android:layout_width="match_parent"
      android:layout_height="wrap_content" android:textColor="#9A9AA0" android:textSize="11sp"
      android:maxLines="1" android:ellipsize="end" android:text=""/>
  </LinearLayout>
</LinearLayout>''')

w('android/app/src/main/res/layout/anime_widget.xml', '''<?xml version="1.0" encoding="utf-8"?>
<LinearLayout xmlns:android="http://schemas.android.com/apk/res/android"
  android:layout_width="match_parent" android:layout_height="match_parent"
  android:orientation="vertical" android:padding="10dp" android:background="@drawable/w_bg_dark">
  <LinearLayout android:layout_width="match_parent" android:layout_height="wrap_content"
    android:orientation="horizontal" android:gravity="center_vertical">
    <TextView android:layout_width="0dp" android:layout_height="wrap_content" android:layout_weight="1"
      android:text="Lanjut Nonton" android:textColor="#FFFFFF" android:textSize="12sp" android:textStyle="bold"/>
    <ImageView android:layout_width="20dp" android:layout_height="20dp" android:src="@drawable/w_logo"/>
  </LinearLayout>
  <FrameLayout android:layout_width="match_parent" android:layout_height="match_parent"
    android:layout_marginTop="6dp">
    <LinearLayout android:id="@+id/listHost" android:layout_width="match_parent"
      android:layout_height="wrap_content" android:orientation="vertical"/>
    <TextView android:id="@+id/tvEmpty" android:layout_width="wrap_content"
      android:layout_height="wrap_content" android:layout_gravity="center"
      android:text="Tonton anime dulu di EVELYN" android:textColor="#6E6E74" android:textSize="12sp"/>
  </FrameLayout>
</LinearLayout>''')

w('android/app/src/main/res/layout/anime_widget_single.xml', '''<?xml version="1.0" encoding="utf-8"?>
<LinearLayout xmlns:android="http://schemas.android.com/apk/res/android"
  android:layout_width="match_parent" android:layout_height="match_parent"
  android:orientation="vertical" android:padding="10dp" android:background="@drawable/w_bg_dark">
  <LinearLayout android:layout_width="match_parent" android:layout_height="wrap_content"
    android:orientation="horizontal" android:gravity="center_vertical">
    <TextView android:layout_width="0dp" android:layout_height="wrap_content" android:layout_weight="1"
      android:text="Lanjut Nonton" android:textColor="#FFFFFF" android:textSize="12sp" android:textStyle="bold"/>
    <ImageView android:layout_width="20dp" android:layout_height="20dp" android:src="@drawable/w_logo"/>
  </LinearLayout>
  <LinearLayout android:id="@+id/singleHost" android:layout_width="match_parent"
    android:layout_height="match_parent" android:orientation="horizontal"
    android:gravity="center_vertical" android:paddingVertical="5dp">
    <FrameLayout android:layout_width="110dp" android:layout_height="64dp"
      android:background="@drawable/w_round_dark">
      <ImageView android:id="@+id/imgThumbA" android:layout_width="match_parent"
        android:layout_height="match_parent" android:scaleType="centerCrop"/>
      <ProgressBar android:id="@+id/barRowA" style="?android:attr/progressBarStyleHorizontal"
        android:layout_width="match_parent" android:layout_height="4dp"
        android:layout_gravity="bottom" android:progressDrawable="@drawable/w_progress_dark"
        android:max="1000" android:progress="0"/>
      <TextView android:id="@+id/tvLeftA" android:layout_width="wrap_content"
        android:layout_height="wrap_content" android:layout_gravity="bottom|end"
        android:background="@drawable/w_overlay_dark" android:textColor="#F2F2F4"
        android:textSize="9sp" android:paddingHorizontal="4dp" android:paddingVertical="1dp" android:text=""/>
    </FrameLayout>
    <LinearLayout android:layout_width="0dp" android:layout_height="wrap_content"
      android:layout_weight="1" android:orientation="vertical" android:layout_marginStart="10dp">
      <TextView android:id="@+id/tvTitleA2" android:layout_width="match_parent"
        android:layout_height="wrap_content" android:textColor="#FFFFFF" android:textSize="13sp"
        android:textStyle="bold" android:maxLines="2" android:ellipsize="end" android:text=""/>
      <TextView android:id="@+id/tvEpA" android:layout_width="match_parent"
        android:layout_height="wrap_content" android:textColor="#9A9AA0" android:textSize="11sp"
        android:maxLines="2" android:ellipsize="end" android:text=""/>
    </LinearLayout>
  </LinearLayout>
</LinearLayout>''')

# ---------- preview images (statis, fallback launcher < Android 12) ----------
os.makedirs('android/app/src/main/res/drawable-nodpi', exist_ok=True)
import base64 as _b64
for _n, _b in [('w_preview_music', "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"), ('w_preview_anime', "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")]:
    open(f'android/app/src/main/res/drawable-nodpi/{_n}.png', 'wb').write(_b64.b64decode(_b))

# ---------- appwidget provider info ----------
w('android/app/src/main/res/xml/music_widget_info.xml', '''<?xml version="1.0" encoding="utf-8"?>
<appwidget-provider xmlns:android="http://schemas.android.com/apk/res/android"
  android:minWidth="250dp" android:minHeight="110dp"
  android:targetCellWidth="4" android:targetCellHeight="2"
  android:maxResizeHeight="300dp" android:maxResizeWidth="340dp"
  android:minResizeWidth="110dp" android:minResizeHeight="110dp"
  android:resizeMode="horizontal|vertical"
  android:widgetCategory="home_screen" android:updatePeriodMillis="1800000"
  android:initialLayout="@layout/music_widget"
  android:previewImage="@drawable/w_preview_music"
  android:previewLayout="@layout/music_widget"
  android:description="@string/mw_desc"/>''')

w('android/app/src/main/res/xml/anime_widget_info.xml', '''<?xml version="1.0" encoding="utf-8"?>
<appwidget-provider xmlns:android="http://schemas.android.com/apk/res/android"
  android:minWidth="250dp" android:minHeight="110dp"
  android:targetCellWidth="4" android:targetCellHeight="2"
  android:resizeMode="horizontal|vertical"
  android:widgetCategory="home_screen" android:updatePeriodMillis="1800000"
  android:initialLayout="@layout/anime_widget"
  android:previewImage="@drawable/w_preview_anime"
  android:previewLayout="@layout/anime_widget"
  android:description="@string/aw_desc"/>''')

# ---------- strings ----------
sw = 'android/app/src/main/res/values/strings.xml'
ss = '''<resources>
    <string name="mw_desc">Widget player musik EVELYN</string>
    <string name="aw_desc">Lanjut nonton anime EVELYN</string>
</resources>
'''
if not os.path.exists(sw):
    open(sw, 'w').write(ss); print('tulis', sw)

# ---------- build.gradle(.kts): core library desugaring (flutter_local_notifications) ----------
for gp in ('android/app/build.gradle.kts', 'android/app/build.gradle'):
    if not os.path.exists(gp):
        continue
    s = open(gp).read()
    if 'coreLibraryDesugaring' in s:
        continue
    if gp.endswith('.kts'):
        if 'compileOptions {' in s:
            s = s.replace('compileOptions {', 'compileOptions {\n        isCoreLibraryDesugaringEnabled = true', 1)
        if 'dependencies {' in s:
            s = s.replace('dependencies {', 'dependencies {\n        coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")', 1)
        else:
            s += '\n\ndependencies {\n    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")\n}\n'
    else:
        if 'compileOptions {' in s:
            s = s.replace('compileOptions {', 'compileOptions {\n        coreLibraryDesugaringEnabled true', 1)
        if 'dependencies {' in s:
            s = s.replace('dependencies {', 'dependencies {\n        coreLibraryDesugaring "com.android.tools:desugar_jdk_libs:2.1.4"', 1)
        else:
            s += '\n\ndependencies {\n    coreLibraryDesugaring "com.android.tools:desugar_jdk_libs:2.1.4"\n}\n'
    open(gp, 'w').write(s)
    print(gp, ': desugaring diaktifkan')

# ---------- manifest: daftarkan receiver widget ----------
mp = 'android/app/src/main/AndroidManifest.xml'
s = open(mp).read()
# Widget men-start MainActivity lewat PendingIntent; singleTop biar gak numpuk instance.
if 'launchMode="singleTop"' not in s and 'android:name=".MainActivity"' in s:
    s = s.replace('android:name=".MainActivity"', 'android:name=".MainActivity"\n            android:launchMode="singleTop"', 1)
    open(mp, 'w').write(s)
    print('manifest: MainActivity singleTop')

if 'MusicWidgetProvider' not in s:
    rec = '''<receiver android:name="id.my.ran.evelyn.MusicWidgetProvider" android:exported="false">
            <intent-filter><action android:name="android.appwidget.action.APPWIDGET_UPDATE"/></intent-filter>
            <meta-data android:name="android.appwidget.provider" android:resource="@xml/music_widget_info"/>
        </receiver>
        <receiver android:name="id.my.ran.evelyn.AnimeWidgetProvider" android:exported="false">
            <intent-filter><action android:name="android.appwidget.action.APPWIDGET_UPDATE"/></intent-filter>
            <meta-data android:name="android.appwidget.provider" android:resource="@xml/anime_widget_info"/>
        </receiver>
    '''
    s = s.replace('</application>', rec + '</application>')
    open(mp, 'w').write(s)
    print('manifest: receiver widget didaftarkan')
print('patch_widgets selesai')
