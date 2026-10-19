import 'playfair_key_generator.dart';

class PlayfairCipher {
  PlayfairCipher(this.key) {
    if (!_keyGenerator.isValidKey(key)) {
      throw ArgumentError('Geçersiz Playfair anahtar matrisi.');
    }
  }

  final List<List<String>> key;

  final PlayfairKeyGenerator _keyGenerator = PlayfairKeyGenerator();

  // Dolgu karakterleri
  static const String filler = 'Ğ';
  static const String alternateFiller = ';';

  // ---------------------------------------------------------
  // ŞİFRELEME
  // ---------------------------------------------------------

  String encrypt(String plainText) {
    if (plainText.isEmpty) {
      return '';
    }

    final text = _prepareText(plainText);
    final pairs = _createPairs(text);

    final result = StringBuffer(); // Bellek performansını artırmak için metin parçalarını gereksiz String nesnesi üretmeden StringBuffer içinde toplar ve aralarına boşluk ekleyerek tek seferde birleştirir.

    for (final pair in pairs) {
      result.write(_transformPair(pair[0], pair[1], decrypt: false));
    }

    return result.toString();
  }

  // ---------------------------------------------------------
  // ŞİFRE ÇÖZME
  // ---------------------------------------------------------

  String decrypt(String encryptedText) {
    if (encryptedText.isEmpty) {
      return '';
    }

    final text = _prepareText(encryptedText);

    if (text.length.isOdd) {
      throw ArgumentError('Şifreli metnin karakter sayısı çift olmalıdır.');
    }

    final result = StringBuffer();

    for (var i = 0; i < text.length; i += 2) {
      result.write(_transformPair(text[i], text[i + 1], decrypt: true));
    }

    return result.toString();
  }

  // ---------------------------------------------------------
  // METNİ HAZIRLAMA
  // ---------------------------------------------------------

  String _prepareText(String text) {
    final normalized = _normalizeTurkish(text);

    for (final char in normalized.split('')) {
      if (!playfairAlphabet.contains(char)) {
        throw ArgumentError('Desteklenmeyen karakter: "$char"');
      }
    }

    return normalized;
  }

  // Türkçe i / ı dönüşümünü doğru yapar.
  String _normalizeTurkish(String text) => normalizePlayfairText(text);

  // ---------------------------------------------------------
  // İKİLİ GRUPLAR OLUŞTURMA
  // ---------------------------------------------------------

  List<List<String>> _createPairs(String text) {
    final chars = text.split('');
    final pairs = <List<String>>[];

    var index = 0;

    while (index < chars.length) {
      final first = chars[index];

      // Son karakter tek kaldıysa dolgu ekle.
      if (index + 1 >= chars.length) {
        pairs.add([first, _getFiller(first)]);

        index++;
        continue;
      }

      final second = chars[index + 1];

      // Aynı iki karakter yan yanaysa
      // araya dolgu karakteri ekle.
      if (first == second) {
        pairs.add([first, _getFiller(first)]);

        index++;
      } else {
        pairs.add([first, second]);

        index += 2;
      }
    }

    return pairs;
  }

  String _getFiller(String character) {
    if (character == filler) {
      return alternateFiller;
    }

    return filler;
  }

  // ---------------------------------------------------------
  // PLAYFAIR KURALLARI
  // ---------------------------------------------------------

  String _transformPair(String first, String second, {required bool decrypt}) {
    final firstPosition = _keyGenerator.positionOf(key, first);

    final secondPosition = _keyGenerator.positionOf(key, second);

    if (firstPosition == null || secondPosition == null) {
      throw StateError('Karakter anahtar matrisinde bulunamadı.');
    }

    final firstRow = firstPosition.x;
    final firstColumn = firstPosition.y;

    final secondRow = secondPosition.x;
    final secondColumn = secondPosition.y;

    // Şifrelemede +1
    // Şifre çözmede -1
    final shift = decrypt ? -1 : 1;

    // 1) Aynı satır
    if (firstRow == secondRow) {
      final newFirstColumn = (firstColumn + shift + kGridSize) % kGridSize;

      final newSecondColumn = (secondColumn + shift + kGridSize) % kGridSize;

      return key[firstRow][newFirstColumn] + key[secondRow][newSecondColumn]; //String concatenation yapılır
    }

    // 2) Aynı sütun
    if (firstColumn == secondColumn) {
      final newFirstRow = (firstRow + shift + kGridSize) % kGridSize;

      final newSecondRow = (secondRow + shift + kGridSize) % kGridSize;

      return key[newFirstRow][firstColumn] + key[newSecondRow][secondColumn];
    }

    // 3) Dikdörtgen
    return key[firstRow][secondColumn] + key[secondRow][firstColumn];
  }
}
