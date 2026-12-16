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
  <corners android:radius="26dp"/>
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

# ---------- layout musik (Desain A minimal) ----------
w('android/app/src/main/res/layout/music_widget.xml', '''<?xml version="1.0" encoding="utf-8"?>
<LinearLayout xmlns:android="http://schemas.android.com/apk/res/android"
  android:layout_width="match_parent" android:layout_height="match_parent"
  android:orientation="vertical" android:padding="14dp"
  android:background="@drawable/w_bg_music">
  <LinearLayout android:layout_width="match_parent" android:layout_height="wrap_content"
    android:orientation="horizontal" android:gravity="center_vertical">
    <FrameLayout android:layout_width="64dp" android:layout_height="64dp"
      android:background="@drawable/w_cover_bg">
      <ImageView android:id="@+id/imgCover" android:layout_width="match_parent"
        android:layout_height="match_parent" android:scaleType="centerCrop"/>
    </FrameLayout>
    <Space android:layout_width="0dp" android:layout_height="1dp" android:layout_weight="1"/>
    <ImageView android:layout_width="26dp" android:layout_height="26dp"
      android:src="@drawable/w_eq" android:layout_marginEnd="4dp"/>
  </LinearLayout>
  <ProgressBar android:id="@+id/barProgress" style="?android:attr/progressBarStyleHorizontal"
    android:layout_width="match_parent" android:layout_height="12dp"
    android:layout_marginTop="12dp" android:progressDrawable="@drawable/w_progress"
    android:max="1000" android:progress="0"/>
  <LinearLayout android:layout_width="match_parent" android:layout_height="wrap_content"
    android:orientation="horizontal" android:gravity="center" android:layout_marginTop="4dp">
    <ImageButton android:id="@+id/btnPrev" android:layout_width="46dp" android:layout_height="46dp"
      android:src="@drawable/w_prev" android:background="@android:color/transparent"
      android:scaleType="centerInside" android:contentDescription="prev"/>
    <ImageButton android:id="@+id/btnPlay" android:layout_width="58dp" android:layout_height="58dp"
      android:src="@drawable/w_pause" android:background="@android:color/transparent"
      android:scaleType="centerInside" android:contentDescription="play"/>
    <ImageButton android:id="@+id/btnNext" android:layout_width="46dp" android:layout_height="46dp"
      android:src="@drawable/w_next" android:background="@android:color/transparent"
      android:scaleType="centerInside" android:contentDescription="next"/>
  </LinearLayout>
  <TextView android:id="@+id/tvTitle" android:layout_width="match_parent" android:layout_height="wrap_content"
    android:textColor="#17171A" android:textSize="13sp" android:textStyle="bold" android:maxLines="1"
    android:ellipsize="end" android:layout_marginTop="4dp" android:text=""/>
  <TextView android:id="@+id/tvArtist" android:layout_width="match_parent" android:layout_height="wrap_content"
    android:textColor="#8A8A90" android:textSize="11sp" android:maxLines="1" android:ellipsize="end" android:text=""/>
</LinearLayout>''')

# ---------- layout musik (Aesthetic) ----------
w('android/app/src/main/res/layout/music_widget_aesthetic.xml', '''<?xml version="1.0" encoding="utf-8"?>
<FrameLayout xmlns:android="http://schemas.android.com/apk/res/android"
  android:layout_width="match_parent" android:layout_height="match_parent">
  <ImageView android:id="@+id/imgBg" android:layout_width="match_parent"
    android:layout_height="match_parent" android:scaleType="centerCrop"/>
  <LinearLayout android:layout_width="match_parent" android:layout_height="match_parent"
    android:orientation="vertical" android:padding="12dp">
    <LinearLayout android:layout_width="match_parent" android:layout_height="wrap_content"
      android:orientation="horizontal" android:gravity="center_vertical">
      <FrameLayout android:layout_width="56dp" android:layout_height="56dp"
        android:background="@drawable/w_round_soft">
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
    <LinearLayout android:layout_width="match_parent" android:layout_height="wrap_content"
      android:orientation="horizontal" android:layout_marginTop="6dp">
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
      android:layout_width="match_parent" android:layout_height="10dp"
      android:layout_marginTop="8dp" android:progressDrawable="@drawable/w_progress"
      android:max="1000" android:progress="0"/>
    <LinearLayout android:layout_width="match_parent" android:layout_height="wrap_content"
      android:orientation="horizontal" android:gravity="center" android:layout_marginTop="2dp">
      <ImageButton android:id="@+id/btnPrev" android:layout_width="42dp" android:layout_height="42dp"
        android:src="@drawable/w_prev" android:background="@android:color/transparent"
        android:scaleType="centerInside" android:contentDescription="prev"/>
      <ImageButton android:id="@+id/btnPlay" android:layout_width="50dp" android:layout_height="50dp"
        android:src="@drawable/w_pause" android:background="@android:color/transparent"
        android:scaleType="centerInside" android:contentDescription="play"/>
      <ImageButton android:id="@+id/btnNext" android:layout_width="42dp" android:layout_height="42dp"
        android:src="@drawable/w_next" android:background="@android:color/transparent"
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

# ---------- appwidget provider info ----------
w('android/app/src/main/res/xml/music_widget_info.xml', '''<?xml version="1.0" encoding="utf-8"?>
<appwidget-provider xmlns:android="http://schemas.android.com/apk/res/android"
  android:minWidth="250dp" android:minHeight="110dp"
  android:targetCellWidth="4" android:targetCellHeight="2"
  android:maxResizeHeight="220dp" android:resizeMode="horizontal|vertical"
  android:widgetCategory="home_screen" android:updatePeriodMillis="1800000"
  android:initialLayout="@layout/music_widget"
  android:description="@string/mw_desc"/>''')

w('android/app/src/main/res/xml/anime_widget_info.xml', '''<?xml version="1.0" encoding="utf-8"?>
<appwidget-provider xmlns:android="http://schemas.android.com/apk/res/android"
  android:minWidth="250dp" android:minHeight="110dp"
  android:targetCellWidth="4" android:targetCellHeight="2"
  android:resizeMode="horizontal|vertical"
  android:widgetCategory="home_screen" android:updatePeriodMillis="1800000"
  android:initialLayout="@layout/anime_widget"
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
