/// Skala kuantitas integer seperseribu (1000 = 1 unit/pcs/kg).
/// Sesuai aturan Kasirku: Qty selalu integer seperseribu untuk mendukung desimal
/// barang timbang (cth 1.5 kg) tanpa floating-point error di SQLite.
const int qtyScale = 1000;

/// Konversi kuantitas tampilan (desimal/angka, cth 1.5 atau 2) ke integer internal (cth 1500 atau 2000).
int toInternalQty(num displayQty) => (displayQty * qtyScale).round();

/// Konversi kuantitas internal (cth 1500 atau 2000) ke desimal tampilan (cth 1.5 atau 2.0).
double toDisplayQty(int internalQty) => internalQty / qtyScale.toDouble();

/// Format kuantitas internal seperseribu ke string tampilan yang rapi.
/// - Jika bulat (cth 2000) -> "2" (atau "2 pcs" jika ada unit)
/// - Jika desimal (cth 1500) -> "1,5" (atau "1,5 kg" jika ada unit)
String formatQty(int internalQty, [String unit = '']) {
  final int whole = internalQty ~/ qtyScale;
  final int frac = (internalQty % qtyScale).abs();
  final String numberStr;

  if (frac == 0) {
    numberStr = '$whole';
  } else {
    // Hilangkan trailing zeros pada desimal
    final String fracStr =
        frac.toString().padLeft(3, '0').replaceAll(RegExp(r'0+$'), '');
    if (internalQty < 0 && whole == 0) {
      numberStr = '-0,$fracStr';
    } else {
      numberStr = '$whole,$fracStr';
    }
  }

  final trimmedUnit = unit.trim();
  if (trimmedUnit.isNotEmpty) {
    return '$numberStr $trimmedUnit';
  }
  return numberStr;
}

/// Parse string seperti "2", "1.5", "1,5", "1,5 kg", atau "2 pcs" menjadi integer seperseribu.
/// Mendukung pemisah desimal berupa titik (.) maupun koma (,).
int parseQty(String input) {
  final trimmed = input.trim();
  if (trimmed.isEmpty) return 0;

  // Normalisasi koma desimal menjadi titik
  final normalized = trimmed.replaceAll(',', '.');

  // Ekstrak angka float yang valid
  final match = RegExp(r'[-+]?\d*\.?\d+').firstMatch(normalized);
  if (match == null) return 0;

  final parsed = double.tryParse(match.group(0)!);
  if (parsed == null) return 0;

  return toInternalQty(parsed);
}

/// Versi nullable dari parseQty untuk keperluan validasi form.
int? tryParseQty(String input) {
  final trimmed = input.trim();
  if (trimmed.isEmpty) return null;

  final normalized = trimmed.replaceAll(',', '.');
  final match = RegExp(r'[-+]?\d*\.?\d+').firstMatch(normalized);
  if (match == null) return null;

  final parsed = double.tryParse(match.group(0)!);
  if (parsed == null) return null;

  return toInternalQty(parsed);
}
