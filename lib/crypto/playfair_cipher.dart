import 'playfair_key_generator.dart';

class PlayfairCipher {
  PlayfairCipher(this.key) {
    if (!_keyGenerator.isValidKey(key)) {
      throw ArgumentError('Geçersiz Playfair anahtar matrisi.');
    }
  }

  final List<List<String>> key;

  final PlayfairKeyGenerator _keyGenerator = PlayfairKeyGenerator();

<<<<<<< HEAD
  // Dolgu karakterleri
  static const String filler = 'Ğ';
  static const String alternateFiller = ';';

=======
  // Dolgu karakteri: aynı harf çiftleri arasına ve son tek harfin yanına eklenir.
  // Çözmede bu karakterler atılır.
  static const String filler = 'Ğ';

  // Kaçış karakteri: metinde gerçekten geçen ';' ve 'Ğ' karakterleri bu işaretle kodlanır.
  static const String escapeChar = ';';

  // ';' karakterinin kodu (kaçış karakterinin ardından gelir).
  static const String escapedSemicolon = '.';

  // 'Ğ' karakterinin kodu (kaçış karakterinin ardından gelir).
  static const String escapedFiller = ',';

>>>>>>> origin/main
  // ---------------------------------------------------------
  // ŞİFRELEME
  // ---------------------------------------------------------

  String encrypt(String plainText) {
    if (plainText.isEmpty) {
      return '';
    }

    final text = _prepareText(plainText);
<<<<<<< HEAD
    final pairs = _createPairs(text);

    final result = StringBuffer();
=======
    final pairs = _createPairs(_escape(text));

    final result = StringBuffer(); // Bellek performansını artırmak için metin parçalarını gereksiz String nesnesi üretmeden StringBuffer içinde toplar ve aralarına boşluk ekleyerek tek seferde birleştirir.
>>>>>>> origin/main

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

<<<<<<< HEAD
    return result.toString();
=======
    return _unescape(result.toString());
>>>>>>> origin/main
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
<<<<<<< HEAD
  String _normalizeTurkish(String text) {
    return text.replaceAll('i', 'İ').replaceAll('ı', 'I').toUpperCase();
  }
=======
  String _normalizeTurkish(String text) => normalizePlayfairText(text);
>>>>>>> origin/main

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
        pairs.add([first, filler]);

        index++;
        continue;
      }

      final second = chars[index + 1];

      // Aynı iki karakter yan yanaysa
      // araya dolgu karakteri ekle.
      if (first == second) {
        pairs.add([first, filler]);

        index++;
      } else {
        pairs.add([first, second]);

        index += 2;
      }
    }

    return pairs;
  }

<<<<<<< HEAD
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

      return key[firstRow][newFirstColumn] + key[secondRow][newSecondColumn];
    }

    // 2) Aynı sütun
    if (firstColumn == secondColumn) {
      final newFirstRow = (firstRow + shift + kGridSize) % kGridSize;

      final newSecondRow = (secondRow + shift + kGridSize) % kGridSize;

      return key[newFirstRow][firstColumn] + key[newSecondRow][secondColumn];
    }

=======
  // ---------------------------------------------------------
  // KAÇIŞ (ESCAPE) İŞLEMLERİ
  // ---------------------------------------------------------

  // Metindeki ';' ve 'Ğ' karakterlerini, dolgu ile karışmayacak şekilde kodlar.
  // ';' -> ';.'  ve  'Ğ' -> ';,'
  // Böylece çözmede dolgu 'Ğ' ile gerçek 'Ğ' ayırt edilebilir.
  String _escape(String text) {
    final buffer = StringBuffer();

    for (final char in text.split('')) {
      if (char == escapeChar) {
        buffer.write('$escapeChar$escapedSemicolon');
      } else if (char == filler) {
        buffer.write('$escapeChar$escapedFiller');
      } else {
        buffer.write(char);
      }
    }

    return buffer.toString();
  }

  // _escape'in tersi: dolguları atar, kaçış dizilerini gerçek karaktere çevirir.
  String _unescape(String text) {
    final buffer = StringBuffer();
    var index = 0;

    while (index < text.length) {
      final char = text[index];

      if (char == filler) {
        // Dolgu: atlanır.
        index++;
      } else if (char == escapeChar) {
        if (index + 1 >= text.length) {
          throw ArgumentError('Şifreli metin yarım bir kaçış dizisiyle bitiyor.');
        }

        final code = text[index + 1];

        if (code == escapedSemicolon) {
          buffer.write(escapeChar);
        } else if (code == escapedFiller) {
          buffer.write(filler);
        } else {
          throw ArgumentError('Geçersiz kaçış dizisi: "$char$code"');
        }

        index += 2;
      } else {
        buffer.write(char);
        index++;
      }
    }

    return buffer.toString();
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

>>>>>>> origin/main
    // 3) Dikdörtgen
    return key[firstRow][secondColumn] + key[secondRow][firstColumn];
  }
}
