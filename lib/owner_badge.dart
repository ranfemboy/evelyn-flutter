import 'package:flutter/material.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

/// Warna & ukuran badge verifikasi owner (segel biru + centang putih).
/// Icon Material 'verified' = segel bergerigi biru dengan centang putih.
const Color kOwnerBadgeColor = Color(0xFF1D9BF0);
const double kOwnerBadgeSize = 16;

/// Widget badge; kembalikan SizedBox.shrink() bila bukan owner.
Widget ownerBadge(bool? isOwner, {double size = kOwnerBadgeSize}) => isOwner == true
    ? Icon(PhosphorIconsFill.sealCheck, size: size, color: kOwnerBadgeColor)
    : const SizedBox.shrink();

/// Baris nama + badge (sejajar vertikal dengan teks).
Widget ownerNameRow(bool? isOwner, String name, TextStyle style,
    {double badgeSize = kOwnerBadgeSize, double gap = 4, MainAxisAlignment align = MainAxisAlignment.start}) {
  if (isOwner != true) return Text(name, style: style);
  return Row(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.center,
    children: [
      Flexible(child: Text(name, style: style, maxLines: 1, overflow: TextOverflow.ellipsis)),
      SizedBox(width: gap),
      ownerBadge(true, size: badgeSize),
    ]);
}
