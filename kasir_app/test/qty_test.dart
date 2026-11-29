import 'package:flutter_test/flutter_test.dart';
import 'package:kasirku/core/qty.dart';

void main() {
  group('qtyScale', () {
    test('skala bernilai 1000 (seperseribu)', () {
      expect(qtyScale, 1000);
    });
  });

  group('toInternalQty', () {
    test('konversi bilangan bulat ke internal', () {
      expect(toInternalQty(1), 1000);
      expect(toInternalQty(2), 2000);
      expect(toInternalQty(10), 10000);
      expect(toInternalQty(0), 0);
    });

    test('konversi bilangan desimal ke internal', () {
      expect(toInternalQty(1.5), 1500);
      expect(toInternalQty(1.25), 1250);
      expect(toInternalQty(0.5), 500);
      expect(toInternalQty(0.001), 1);
    });

    test('konversi bilangan negatif', () {
      expect(toInternalQty(-1.5), -1500);
      expect(toInternalQty(-2), -2000);
    });
  });

  group('toDisplayQty', () {
    test('konversi internal bulat ke display double', () {
      expect(toDisplayQty(1000), 1.0);
      expect(toDisplayQty(2000), 2.0);
      expect(toDisplayQty(0), 0.0);
    });

    test('konversi internal pecahan ke display double', () {
      expect(toDisplayQty(1500), 1.5);
      expect(toDisplayQty(1250), 1.25);
      expect(toDisplayQty(500), 0.5);
      expect(toDisplayQty(1), 0.001);
    });

    test('konversi internal negatif', () {
      expect(toDisplayQty(-1500), -1.5);
    });
  });

  group('formatQty', () {
    test('format bilangan bulat tanpa unit', () {
      expect(formatQty(1000), '1');
      expect(formatQty(2000), '2');
      expect(formatQty(0), '0');
    });

    test('format bilangan bulat dengan unit', () {
      expect(formatQty(2000, 'pcs'), '2 pcs');
      expect(formatQty(1000, 'ikat'), '1 ikat');
      expect(formatQty(0, 'porsi'), '0 porsi');
    });

    test('format bilangan desimal tanpa unit (koma sebagai pemisah, tanpa trailing zero)', () {
      expect(formatQty(1500), '1,5');
      expect(formatQty(1250), '1,25');
      expect(formatQty(1005), '1,005');
      expect(formatQty(500), '0,5');
      expect(formatQty(1), '0,001');
    });

    test('format bilangan desimal dengan unit', () {
      expect(formatQty(1500, 'kg'), '1,5 kg');
      expect(formatQty(1250, 'liter'), '1,25 liter');
      expect(formatQty(500, 'gram'), '0,5 gram');
    });

    test('format nilai negatif', () {
      expect(formatQty(-1500), '-1,5');
      expect(formatQty(-500), '-0,5');
      expect(formatQty(-2000, 'pcs'), '-2 pcs');
    });
  });

  group('parseQty', () {
    test('parse string bilangan bulat', () {
      expect(parseQty('2'), 2000);
      expect(parseQty('10'), 10000);
      expect(parseQty('0'), 0);
    });

    test('parse string dengan titik sebagai desimal', () {
      expect(parseQty('1.5'), 1500);
      expect(parseQty('1.25'), 1250);
      expect(parseQty('0.5'), 500);
      expect(parseQty('0.001'), 1);
    });

    test('parse string dengan koma sebagai desimal', () {
      expect(parseQty('1,5'), 1500);
      expect(parseQty('1,25'), 1250);
      expect(parseQty('0,5'), 500);
      expect(parseQty('0,001'), 1);
    });

    test('parse string yang mengandung nama satuan/unit', () {
      expect(parseQty('2 pcs'), 2000);
      expect(parseQty('1,5 kg'), 1500);
      expect(parseQty('0.75 liter'), 750);
    });

    test('parse string negatif', () {
      expect(parseQty('-1.5'), -1500);
      expect(parseQty('-1,5 kg'), -1500);
    });

    test('parse string tidak valid atau kosong', () {
      expect(parseQty(''), 0);
      expect(parseQty('   '), 0);
      expect(parseQty('abc'), 0);
    });
  });

  group('tryParseQty', () {
    test('mengembalikan int jika string valid', () {
      expect(tryParseQty('2'), 2000);
      expect(tryParseQty('1,5'), 1500);
      expect(tryParseQty('1.5 kg'), 1500);
    });

    test('mengembalikan null jika string tidak mengandung angka valid', () {
      expect(tryParseQty(''), isNull);
      expect(tryParseQty('   '), isNull);
      expect(tryParseQty('abc'), isNull);
    });
  });
}
