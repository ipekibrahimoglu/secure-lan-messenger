import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_application_1/crypto/playfair_cipher.dart';
import 'package:flutter_application_1/crypto/playfair_key_generator.dart';

void main() {
  // Kurallar elle kontrol edilebilsin diye alfabe sırasıyla dizilmiş sabit kare:
  //   A B C Ç D E
  //   F G Ğ H I İ
  //   J K L M N O
  //   Ö P R S Ş T
  //   U Ü V Y Z ' '
  //   . , ! ? : ;
  final sortedKey = List.generate(
    kGridSize,
    (row) => playfairAlphabet.sublist(row * kGridSize, (row + 1) * kGridSize),
  );
  final rules = PlayfairCipher(sortedKey);

  group('Playfair kuralları', () {
    test('aynı satır: her harf bir sağdakiyle değişir', () {
      expect(rules.encrypt('AB'), equals('BC'));
      expect(rules.decrypt('BC'), equals('AB'));
    });

    test('aynı satır: satır sonundan başa döner', () {
      expect(rules.encrypt('DE'), equals('EA'));
      expect(rules.decrypt('EA'), equals('DE'));
    });

    test('aynı sütun: her harf bir alttakiyle değişir', () {
      expect(rules.encrypt('AF'), equals('FJ'));
      expect(rules.decrypt('FJ'), equals('AF'));
    });

    test('aynı sütun: sütun sonundan başa döner', () {
      expect(rules.encrypt('U.'), equals('.A'));
      expect(rules.decrypt('.A'), equals('U.'));
    });

    test('dikdörtgen: harfler karşı köşelerle değişir', () {
      // A (0. satır, 0. sütun) ve K (2. satır, 1. sütun)
      expect(rules.encrypt('AK'), equals('BJ'));
      expect(rules.decrypt('BJ'), equals('AK'));
    });
  });
}
