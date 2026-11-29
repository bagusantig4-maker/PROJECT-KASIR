import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

final _rupiahFormatNoSpace = NumberFormat.currency(
  locale: 'id_ID',
  symbol: 'Rp',
  decimalDigits: 0,
);

final _rupiahFormatWithSpace = NumberFormat.currency(
  locale: 'id_ID',
  symbol: 'Rp ',
  decimalDigits: 0,
);

final _ribuanFormat = NumberFormat('#,###', 'id_ID');

final _tanggalFormat = DateFormat('d MMM y', 'id_ID');

/// Format integer nominal rupiah ke representasi mata uang Indonesia.
/// Sesuai aturan Kasirku: Uang selalu integer rupiah (int), tidak pernah double.
///
/// Contoh:
/// - `formatRupiah(12500)` -> `"Rp12.500"`
/// - `formatRupiah(12500, withSpace: true)` -> `"Rp 12.500"`
/// - `formatRupiah(0)` -> `"Rp0"`
/// - `formatRupiah(-12500)` -> `"-Rp12.500"`
String formatRupiah(int nominal, {bool withSpace = false}) {
  final formatter = withSpace ? _rupiahFormatWithSpace : _rupiahFormatNoSpace;
  return formatter.format(nominal);
}

/// Alias ringkas untuk `formatRupiah`.
String rupiah(int nominal, {bool withSpace = false}) =>
    formatRupiah(nominal, withSpace: withSpace);

/// Format integer nominal menjadi representasi angka bertitik pemisah ribuan
/// tanpa simbol mata uang (cth: `10000` -> `"10.000"`, `0` -> `"0"`).
String formatRibuan(int nominal) {
  if (nominal == 0) return '0';
  final isNegative = nominal < 0;
  final absVal = nominal.abs();
  final formatted = _ribuanFormat.format(absVal);
  return isNegative ? '-$formatted' : formatted;
}

/// Formatter input teks yang otomatis memformat angka dengan pemisah ribuan titik secara real-time
/// saat pengguna mengetik (misal: 10000 otomatis menjadi 10.000).
class ThousandsSeparatorInputFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    if (newValue.text.isEmpty) {
      return newValue;
    }

    // Ambil hanya digit murni
    final cleanDigits = newValue.text.replaceAll(RegExp(r'[^\d]'), '');
    if (cleanDigits.isEmpty) {
      return const TextEditingValue(
        text: '',
        selection: TextSelection.collapsed(offset: 0),
      );
    }

    final number = int.tryParse(cleanDigits);
    if (number == null) return oldValue;

    final formatted = formatRibuan(number);

    // Hitung posisi kursor relatif dari belakang teks agar tidak melompat
    final cursorFromEnd = newValue.text.length - newValue.selection.end;
    final newOffset =
        (formatted.length - cursorFromEnd).clamp(0, formatted.length);

    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: newOffset),
    );
  }
}

/// Parse string nominal rupiah kembali menjadi integer rupiah.
///
/// Mendukung format seperti:
/// - `"12.500"` -> `12500`
/// - `"Rp12.500"` -> `12500`
/// - `"Rp 12.500"` -> `12500`
/// - `"12500"` -> `12500`
/// - `"-12.500"` -> `-12500`
/// - `"-Rp 12.500"` -> `-12500`
/// - `"12.500,00"` -> `12500` (mengabaikan desimal/sen)
///
/// Mengembalikan 0 jika string kosong atau tidak mengandung digit.
int parseRupiah(String input) {
  final trimmed = input.trim();
  if (trimmed.isEmpty) return 0;

  final isNegative = trimmed.contains('-');

  // Jika ada pemisah desimal sen (,), abaikan bagian sen
  String sanitized = trimmed;
  if (sanitized.contains(',')) {
    sanitized = sanitized.split(',').first;
  }

  final digits = sanitized.replaceAll(RegExp(r'[^\d]'), '');
  if (digits.isEmpty) return 0;

  final val = int.tryParse(digits) ?? 0;
  return isNegative ? -val : val;
}

/// Parse string nominal rupiah menjadi nullable integer.
/// Mengembalikan null jika input kosong atau tidak mengandung digit valid.
int? tryParseRupiah(String input) {
  final trimmed = input.trim();
  if (trimmed.isEmpty) return null;

  final isNegative = trimmed.contains('-');

  String sanitized = trimmed;
  if (sanitized.contains(',')) {
    sanitized = sanitized.split(',').first;
  }

  final digits = sanitized.replaceAll(RegExp(r'[^\d]'), '');
  if (digits.isEmpty) return null;

  final val = int.tryParse(digits);
  if (val == null) return null;
  return isNegative ? -val : val;
}

/// Format tanggal standar Kasirku ('d MMM y', cth: "17 Nov 2026").
/// Memerlukan `initializeDateFormatting('id_ID')` dipanggil sekali saat startup.
String formatTanggal(DateTime waktu) => _tanggalFormat.format(waktu);

/// Alias ringkas untuk `formatTanggal`.
String tanggal(DateTime waktu) => formatTanggal(waktu);
