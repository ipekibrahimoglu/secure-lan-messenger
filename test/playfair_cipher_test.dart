import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_application_1/crypto/playfair_cipher.dart';
import 'package:flutter_application_1/crypto/playfair_key_generator.dart';

void main() {
  final cipher = PlayfairCipher(playfairKeyFromPassphrase('TRAKYA'));

  // Şifrele-çöz sonucu, normalize edilmiş orijinal metinle birebir aynı olmalı.
  final samples = <String>[
    'MERHABA', // tek sayıda harf: sona dolgu eklenir
    'BASSET', // aynı harf çifti: ara dolgu eklenir
    'AA',
    'A',
    'AAAA',
    'ŞİFRE; Ğ.', // gerçek ';' ve 'Ğ' karakterleri (kaçış gerektirir)
    'ĞĞ;;', // yalnızca kaçış gerektiren karakterler
    'ABC DEF!?:',
    'ıi İI',
  ];

  for (final sample in samples) {
    test('gidiş-dönüş birebir aynı: "$sample"', () {
      final encrypted = cipher.encrypt(sample);
      final decrypted = cipher.decrypt(encrypted);

      expect(decrypted, equals(normalizePlayfairText(sample)));
    });
  }

  test('boş metin boş kalır', () {
    expect(cipher.encrypt(''), isEmpty);
    expect(cipher.decrypt(''), isEmpty);
  });

  test('şifreli metin her zaman çift uzunlukta', () {
    for (final sample in samples) {
      expect(cipher.encrypt(sample).length.isEven, isTrue, reason: sample);
    }
  });

  test('desteklenmeyen karakter hata verir', () {
    expect(() => cipher.encrypt('Q'), throwsArgumentError);
  });
}
