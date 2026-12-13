import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class S {
  final String code;
  const S(this.code);
  static S of(BuildContext c) => Localizations.of<S>(c, S) ?? const S('id');
  String t(String k) => _m[code]?[k] ?? _m['id']![k] ?? k;
  static const LocalizationsDelegate<S> delegate = _SD();

  static const Map<String, Map<String, String>> _m = {
    'id': {
      'nav_home': 'Home', 'nav_playlist': 'Playlist', 'nav_settings': 'Pengaturan',
      'glass_clear': 'Bening', 'glass_blur': 'Blur',
      'g_pagi': 'Selamat pagi', 'g_siang': 'Selamat siang', 'g_sore': 'Selamat sore', 'g_malam': 'Selamat malam',
      'search': 'Cari', 'queue': 'Antrean', 'recent': 'Terakhir diputar',
      'search_hint': 'Lagu, artis...',
      'queue_empty_hint': 'Kosong. Geser lagu ke kanan untuk menambah.',
      'login_tag': 'Musik tanpa batas.\nDalam satu tempat.',
      'login_google': 'Lanjutkan dengan Google', 'login_github': 'Lanjutkan dengan GitHub',
      'login_terms': 'Dengan masuk, kamu menyetujui ketentuan penggunaan EVELYN.',
      'settings': 'Pengaturan', 'profile': 'Profil',
      's_appearance': 'Tampilan', 's_language': 'Bahasa', 's_player': 'Pemutar',
      's_permissions': 'Izin', 's_about': 'Tentang', 's_session': 'Sesi',
      'theme_dark': 'Malam', 'theme_light': 'Putih', 'follow_system': 'Ikuti sistem',
      'island': 'Pil melayang', 'overlay': 'Tampil di atas aplikasi',
      'version': 'Versi', 'privacy': 'Kebijakan Privasi', 'terms': 'Syarat Penggunaan', 'logout': 'Keluar',
      'playlists': 'Playlist', 'pl_count': '{n} playlist', 'songs_n': '{n} lagu',
      'no_playlists': 'Belum ada playlist. Ketuk + untuk membuat, atau impor dari YouTube Music / Spotify.',
      'liked': 'Disukai', 'liked_empty': 'Belum ada lagu disukai. Ketuk ikon hati di lagu mana pun.',
      'new_playlist': 'Playlist baru', 'cancel': 'Batal', 'save': 'Simpan', 'lyrics_empty': 'Lirik belum tersedia',
      'play_next': 'Putar berikutnya', 'queued': 'Masuk antrean', 'added_to': 'Ditambahkan ke {n}',
      'play_all': 'Putar semua',
      'empty_pl': 'Kosong. Tekan lama atau ⋮ pada lagu untuk menambah.',
      'rename': 'Ganti nama', 'delete_pl': 'Hapus playlist',
      'cover_changed': 'Cover diganti', 'upload_fail': 'Gagal mengunggah',
      'share_text': 'Dengarkan playlist "{n}" di EVELYN\n{u}',
      'now_playing': 'Sedang diputar', 'no_song': 'Belum ada lagu',
      'next_up': 'Berikutnya: {n}', 'queue_empty': 'Antrean kosong',
      'p_rename': 'Ganti nama tampilan', 'p_avatar': 'Ganti foto profil', 'p_banner': 'Ganti banner',
      'p_banner_hint': 'Ketuk untuk pasang banner',
      'imp_title': 'Impor playlist', 'imp_btn': 'Impor',
      'imp_hint': 'Tempel link playlist YouTube Music atau Spotify (publik).',
      'imp_matching': 'Mencocokkan lagu {d}/{t}', 'imp_caching': 'Mengunduh lagu {d}/{t}',
      'imp_done': 'Selesai. Playlist "{n}" siap diputar.',
      'imp_int_full': 'Server sempat dimulai ulang. Playlist sudah masuk, audio disiapkan saat lagu diputar.',
      'imp_int_part': 'Impor terhenti di {d}/{t} karena server dimulai ulang. Lagu yang sudah masuk tetap ada di playlist.',
      'imp_missing': '{n} lagu tidak ditemukan', 'imp_show': 'Lihat daftar', 'imp_hide': 'Sembunyikan',
      'imp_nolist': 'Daftar tidak tersedia.', 'imp_noconn': 'Tidak bisa terhubung', 'imp_fail': 'Gagal',
      'imp_r_nf': 'tidak ditemukan', 'imp_r_save': 'gagal disimpan', 'imp_r_err': 'error saat mencari',
      'p_name': 'Nama tampilan', 'p_saved': 'Tersimpan', 'st_playlists': 'Playlist', 'st_songs': 'Lagu', 'p_photo_s': 'Foto', 'p_banner_s': 'Banner',
      'imp_open': 'Buka playlist', 'imp_ok': 'Playlist "{n}" siap diputar',
      'by_owner': 'oleh {n}', 'pl_missing': 'Playlist tidak ditemukan',
    },
    'en': {
      'nav_home': 'Home', 'nav_playlist': 'Playlist', 'nav_settings': 'Settings',
      'glass_clear': 'Clear', 'glass_blur': 'Blur',
      'g_pagi': 'Good morning', 'g_siang': 'Good afternoon', 'g_sore': 'Good evening', 'g_malam': 'Good evening',
      'search': 'Search', 'queue': 'Queue', 'recent': 'Recently played',
      'search_hint': 'Songs, artists...',
      'queue_empty_hint': 'Empty. Swipe a song to the right to add it.',
      'login_tag': 'Music without limits.\nAll in one place.',
      'login_google': 'Continue with Google', 'login_github': 'Continue with GitHub',
      'login_terms': "By signing in, you agree to EVELYN's terms of use.",
      'settings': 'Settings', 'profile': 'Profile',
      's_appearance': 'Appearance', 's_language': 'Language', 's_player': 'Player',
      's_permissions': 'Permissions', 's_about': 'About', 's_session': 'Session',
      'theme_dark': 'Dark', 'theme_light': 'Light', 'follow_system': 'System',
      'island': 'Floating pill', 'overlay': 'Display over other apps',
      'version': 'Version', 'privacy': 'Privacy Policy', 'terms': 'Terms of Service', 'logout': 'Log out',
      'playlists': 'Playlists', 'pl_count': '{n} playlists', 'songs_n': '{n} songs',
      'no_playlists': 'No playlists yet. Tap + to create one, or import from YouTube Music / Spotify.',
      'liked': 'Liked', 'liked_empty': 'No liked songs yet. Tap the heart on any song.',
      'new_playlist': 'New playlist', 'cancel': 'Cancel', 'save': 'Save', 'lyrics_empty': 'Lyrics not available',
      'play_next': 'Play next', 'queued': 'Added to queue', 'added_to': 'Added to {n}',
      'play_all': 'Play all',
      'empty_pl': 'Empty. Long-press or tap ⋮ on a song to add it.',
      'rename': 'Rename', 'delete_pl': 'Delete playlist',
      'cover_changed': 'Cover changed', 'upload_fail': 'Upload failed',
      'share_text': 'Listen to the playlist "{n}" on EVELYN\n{u}',
      'now_playing': 'Now playing', 'no_song': 'No song yet',
      'next_up': 'Up next: {n}', 'queue_empty': 'Queue is empty',
      'p_rename': 'Change display name', 'p_avatar': 'Change profile photo', 'p_banner': 'Change banner',
      'p_banner_hint': 'Tap to set a banner',
      'imp_title': 'Import playlist', 'imp_btn': 'Import',
      'imp_hint': 'Paste a public YouTube Music or Spotify playlist link.',
      'imp_matching': 'Matching songs {d}/{t}', 'imp_caching': 'Downloading songs {d}/{t}',
      'imp_done': 'Done. Playlist "{n}" is ready to play.',
      'imp_int_full': 'The server restarted. The playlist is in; audio is prepared when a song plays.',
      'imp_int_part': 'Import stopped at {d}/{t} because the server restarted. Songs already added stay in the playlist.',
      'imp_missing': '{n} songs not found', 'imp_show': 'Show list', 'imp_hide': 'Hide',
      'imp_nolist': 'List not available.', 'imp_noconn': "Can't connect", 'imp_fail': 'Failed',
      'imp_r_nf': 'not found', 'imp_r_save': 'could not be saved', 'imp_r_err': 'error while searching',
      'p_name': 'Display name', 'p_saved': 'Saved', 'st_playlists': 'Playlists', 'st_songs': 'Songs', 'p_photo_s': 'Photo', 'p_banner_s': 'Banner',
      'imp_open': 'Open playlist', 'imp_ok': 'Playlist "{n}" is ready',
      'by_owner': 'by {n}', 'pl_missing': 'Playlist not found',
    },
  };
}

class _SD extends LocalizationsDelegate<S> {
  const _SD();
  @override bool isSupported(Locale l) => true;
  @override Future<S> load(Locale l) => SynchronousFuture<S>(S(l.languageCode));
  @override bool shouldReload(_SD old) => false;
}

extension L10n on BuildContext {
  String t(String k) => S.of(this).t(k);
}

String greet(BuildContext c) {
  final h = DateTime.now().hour;
  return c.t(h < 11 ? 'g_pagi' : h < 15 ? 'g_siang' : h < 18 ? 'g_sore' : 'g_malam');
}

class Lang {
  static const _s = FlutterSecureStorage();
  static final code = ValueNotifier<String?>(null); // null = ikuti sistem
  static const supported = [Locale('id'), Locale('en')];
  static final delegates = <LocalizationsDelegate<dynamic>>[
    S.delegate, GlobalMaterialLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate, GlobalCupertinoLocalizations.delegate];

  static Future<void> load() async {
    try {
      final v = await _s.read(key: 'lang');
      code.value = (v == 'id' || v == 'en') ? v : null;
    } catch (_) {}
  }

  static Future<void> set(String? v) async {
    code.value = v;
    try { await _s.write(key: 'lang', value: v ?? 'system'); } catch (_) {}
  }
}
