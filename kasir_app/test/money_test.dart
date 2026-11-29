import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:kasirku/core/money.dart';

void main() {
  setUpAll(() async {
    await initializeDateFormatting('id_ID');
  });

  group('formatRupiah', () {
    test('format nominal nol', () {
      expect(formatRupiah(0), 'Rp0');
      expect(formatRupiah(0, withSpace: true), 'Rp 0');
    });

    test('format nominal ratusan dan ribuan', () {
      expect(formatRupiah(500), 'Rp500');
      expect(formatRupiah(12500), 'Rp12.500');
      expect(formatRupiah(12500, withSpace: true), 'Rp 12.500');
    });

    test('format nominal jutaan dan ratusan juta', () {
      expect(formatRupiah(1250000), 'Rp1.250.000');
      expect(formatRupiah(100000000), 'Rp100.000.000');
      expect(formatRupiah(1250000, withSpace: true), 'Rp 1.250.000');
    });

    test('format nominal negatif', () {
      expect(formatRupiah(-12500), '-Rp12.500');
      expect(formatRupiah(-12500, withSpace: true), '-Rp 12.500');
    });

    test('alias rupiah() berperilaku sama dengan formatRupiah()', () {
      expect(rupiah(12500), formatRupiah(12500));
      expect(rupiah(12500, withSpace: true), formatRupiah(12500, withSpace: true));
    });
  });

  group('formatRibuan', () {
    test('format nominal 10000 menjadi 10.000', () {
      expect(formatRibuan(10000), '10.000');
    });

    test('format nominal nol dan ratusan', () {
      expect(formatRibuan(0), '0');
      expect(formatRibuan(500), '500');
    });

    test('format nominal jutaan dan ratusan juta', () {
      expect(formatRibuan(1250000), '1.250.000');
      expect(formatRibuan(100000000), '100.000.000');
    });

    test('format nominal negatif', () {
      expect(formatRibuan(-10000), '-10.000');
    });
  });

  group('ThousandsSeparatorInputFormatter', () {
    test('memformat input polos 10000 menjadi 10.000', () {
      final formatter = ThousandsSeparatorInputFormatter();
      final res = formatter.formatEditUpdate(
        TextEditingValue.empty,
        const TextEditingValue(
          text: '10000',
          selection: TextSelection.collapsed(offset: 5),
        ),
      );
      expect(res.text, '10.000');
      expect(res.selection.end, 6);
    });

    test('mempertahankan teks kosong jika dihapus semua', () {
      final formatter = ThousandsSeparatorInputFormatter();
      final res = formatter.formatEditUpdate(
        const TextEditingValue(
          text: '1',
          selection: TextSelection.collapsed(offset: 1),
        ),
        TextEditingValue.empty,
      );
      expect(res.text, '');
    });
  });

  group('parseRupiah', () {
    test('parse string dengan titik ribuan', () {
      expect(parseRupiah('12.500'), 12500);
      expect(parseRupiah('1.250.000'), 1250000);
    });

    test('parse string dengan prefix Rp dan spasi', () {
      expect(parseRupiah('Rp12.500'), 12500);
      expect(parseRupiah('Rp 12.500'), 12500);
      expect(parseRupiah('  Rp 1.250.000  '), 1250000);
    });

    test('parse angka polos', () {
      expect(parseRupiah('12500'), 12500);
      expect(parseRupiah('0'), 0);
      expect(parseRupiah('Rp0'), 0);
      expect(parseRupiah('Rp 0'), 0);
    });

    test('parse dengan desimal sen mengabaikan sen', () {
      expect(parseRupiah('12.500,00'), 12500);
      expect(parseRupiah('12.500,50'), 12500);
      expect(parseRupiah('Rp 12.500,99'), 12500);
    });

    test('parse nominal negatif', () {
      expect(parseRupiah('-12.500'), -12500);
      expect(parseRupiah('-Rp12.500'), -12500);
      expect(parseRupiah('Rp -12.500'), -12500);
    });

    test('parse edge cases: kosong atau non-digit', () {
      expect(parseRupiah(''), 0);
      expect(parseRupiah('   '), 0);
      expect(parseRupiah('Rp'), 0);
      expect(parseRupiah('abc'), 0);
    });
  });

  group('tryParseRupiah', () {
    test('mengembalikan int jika valid', () {
      expect(tryParseRupiah('Rp 12.500'), 12500);
      expect(tryParseRupiah('12500'), 12500);
      expect(tryParseRupiah('-12.500'), -12500);
    });

    test('mengembalikan null jika tidak valid', () {
      expect(tryParseRupiah(''), isNull);
      expect(tryParseRupiah('   '), isNull);
      expect(tryParseRupiah('abc'), isNull);
      expect(tryParseRupiah('Rp'), isNull);
    });
  });

  group('formatTanggal / tanggal', () {
    test('format tanggal ke d MMM y Bahasa Indonesia', () {
      final date = DateTime(2026, 11, 17);
      expect(formatTanggal(date), '17 Nov 2026');
      expect(tanggal(date), '17 Nov 2026');
    });
  });
}
