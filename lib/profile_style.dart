// Konstanta tampilan profil gaya Discord (Tugas 1) — semua ukuran/label
// dikumpulkan di sini supaya mudah disetel tanpa menyentuh logika.
import 'dart:ui';

class ProfileStyle {
  // Sheet
  static const double sheetFactor = 0.92; // tinggi sheet ~92% layar
  static const double sheetRadius = 24;
  static const double handleW = 36, handleH = 4;

  // Banner & avatar
  static const double bannerH = 120; // ~rasio 3:1
  static const double avatarR = 36;  // diameter 72dp
  static const double avatarRing = 4;
  static const double avatarTotal = (avatarR + avatarRing) * 2; // 80dp
  static const double avatarLeft = 16;
  static const double flagBtn = 36;
  static const double flagMargin = 12;
  static const double statusDot = 16;

  // Identitas & tombol
  static const double nameSize = 22;
  static const double usernameSize = 15;
  static const double actionH = 44;
  static const Color actionBg = Color(0xFF2A2A2A); // abu gelap terisi (tanpa garis)

  // Tab
  static const double tabUnderlineH = 3;
  static const List<String> tabs = ['Main', 'Playlist', 'Activity'];

  // Mutual friends
  static const double mutualAvatarR = 18; // 36dp
  static const int mutualMax = 5;

  // Playlist grid
  static const double plRadius = 12;
  static const int plColumns = 2;
  static const double plGap = 12;
  static const double plPaddingH = 16;
  static const double plTextH = 52; // judul + "N lagu" di bawah sampul

  // Activity
  static const double npCover = 56;
  static const double likedCover = 44;
  static const int likedMax = 10;

  // Warna (hitam-putih; gradien fallback banner)
  static const Color sheetBg = Color(0xFF111111);
  static const Color darkGray = Color(0xFF1E1E1E);
  static const List<Color> bannerFallback = [Color(0xFF2A2A2A), Color(0xFF161616)];
}
