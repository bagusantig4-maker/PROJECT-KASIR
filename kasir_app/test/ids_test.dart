import 'package:flutter_test/flutter_test.dart';
import 'package:kasirku/core/ids.dart';

void main() {
  group('ids', () {
    test('generateId menghasilkan string UUID v7 yang valid', () {
      final id = generateId();
      expect(id, isNotEmpty);
      expect(isValidId(id), isTrue);
      // Format 8-4-4-4-12 hex chars
      expect(
        RegExp(r'^[0-9a-f]{8}-[0-9a-f]{4}-7[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
                caseSensitive: false)
            .hasMatch(id),
        isTrue,
      );
    });

    test('generateId menghasilkan id yang unik berurutan', () {
      final id1 = generateId();
      final id2 = generateId();
      expect(id1, isNot(equals(id2)));
    });

    test('isValidId memvalidasi UUID dengan benar', () {
      expect(isValidId('018e6900-34fa-7b72-885d-856627063d91'), isTrue);
      expect(isValidId('invalid-uuid'), isFalse);
      expect(isValidId(''), isFalse);
    });
  });
}
