import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Token terpusat untuk durasi, kurva pegas (spring physics), dan haptik.
class MotionTokens {
  MotionTokens._();

  // Durations
  static const Duration durationInstant = Duration(milliseconds: 100);
  static const Duration durationFast = Duration(milliseconds: 180);
  static const Duration durationNormal = Duration(milliseconds: 280);
  static const Duration durationMedium = Duration(milliseconds: 380);
  static const Duration durationSlow = Duration(milliseconds: 550);

  // Physics Curves (Apple-inspired Spring & Easing)
  /// Kurva pegas responsif untuk kompresi tombol & kartu (sedikit overshoot yang memuaskan)
  static const Curve springBounce = Cubic(0.34, 1.45, 0.64, 1.0);

  /// Kurva pelambatan halus untuk transisi halaman dan dialog
  static const Curve easeOutDecel = Cubic(0.16, 1.0, 0.3, 1.0);

  /// Kurva percepatan pelambatan simetris untuk morphing dan lembaran
  static const Curve easeInOutSmooth = Cubic(0.4, 0.0, 0.2, 1.0);

  /// Kurva elastis lembut untuk badge count atau notifikasi
  static const Curve elasticPunch = Cubic(0.175, 0.885, 0.32, 1.275);

  // Haptic Feedback Helpers
  /// Haptik ringan untuk tap tombol, pemilihan chip, atau tab switch
  static void lightImpact() {
    HapticFeedback.lightImpact();
  }

  /// Haptik pemilihan item, checkbox, stepper
  static void selectionClick() {
    HapticFeedback.selectionClick();
  }

  /// Haptik sedang untuk aksi penting (cth: bayar sukses, scan barcode berhasil, draf tersimpan)
  static void mediumImpact() {
    HapticFeedback.mediumImpact();
  }

  /// Haptik peringatan / getar ganda untuk aksi berbahaya (cth: void transaksi, hapus item)
  static void heavyImpact() {
    HapticFeedback.heavyImpact();
  }
}
