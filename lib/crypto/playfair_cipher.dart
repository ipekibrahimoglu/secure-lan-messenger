import 'dart:math';

/// 6x6 Playfair matrisi.
const int kGridSize = 6;

/// Türkçe alfabe.
/// Q, W ve X Türkçe alfabede olmadığı için bulunmuyor.
const List<String> turkishLetters = [
  'A',
  'B',
  'C',
  'Ç',
  'D',
  'E',
  'F',
  'G',
  'Ğ',
  'H',
  'I',
  'İ',
  'J',
  'K',
  'L',
  'M',
  'N',
  'O',
  'Ö',
  'P',
  'R',
  'S',
  'Ş',
  'T',
  'U',
  'Ü',
  'V',
  'Y',
  'Z',
];

/// 29 harfi 36 karaktere tamamlamak için kullanılan
/// 7 ekstra karakter.
const List<String> extraPunctuation = [' ', '.', ',', '!', '?', ':', ';'];

/// 29 Türkçe harf + 7 özel karakter = 36 karakter.
final List<String> playfairAlphabet = [...turkishLetters, ...extraPunctuation];

/// ------------------------------------------------------------
/// ANAHTAR ÜRETİCİ
/// ------------------------------------------------------------

class PlayfairKeyGenerator {
  PlayfairKeyGenerator({Random? random}) : _random = random ?? Random.secure();

  final Random _random;

  /// 36 karakteri rastgele karıştırır
  /// ve 6x6 matris haline getirir.
  List<List<String>> generateKey() {
    final shuffled = List<String>.from(playfairAlphabet)..shuffle(_random);

    return List.generate(
      kGridSize,
      (row) => shuffled.sublist(row * kGridSize, (row + 1) * kGridSize),
    );
  }

  /// Matris gerçekten geçerli mi kontrol eder.
  bool isValidKey(List<List<String>> grid) {
    if (grid.length != kGridSize) {
      return false;
    }

    for (final row in grid) {
      if (row.length != kGridSize) {
        return false;
      }
    }

    final flattened = grid.expand((row) => row).toList();

    if (flattened.length != playfairAlphabet.length) {
      return false;
    }

    final expected = Set<String>.from(playfairAlphabet);

    final actual = Set<String>.from(flattened);

    return flattened.length == actual.length &&
        expected.length == actual.length &&
        expected.containsAll(actual);
  }

  /// Bir karakterin matristeki konumunu bulur.
  Point<int>? positionOf(List<List<String>> grid, String char) {
    final normalized = normalizeTurkish(char);

    for (var row = 0; row < grid.length; row++) {
      for (var column = 0; column < grid[row].length; column++) {
        if (grid[row][column] == normalized) {
          return Point<int>(row, column);
        }
      }
    }

    return null;
  }
}

/// ------------------------------------------------------------
/// TÜRKÇE BÜYÜK HARFE ÇEVİRME
/// ------------------------------------------------------------

String normalizeTurkish(String text) {
  /// Dart'ın normal toUpperCase işlemi
  /// i -> I yapabileceği için Türkçe i/ı durumunu
  /// önce kendimiz düzeltiyoruz.
  return text.replaceAll('i', 'İ').replaceAll('ı', 'I').toUpperCase();
}

/// ------------------------------------------------------------
/// ANAHTARI STRING'E ÇEVİRME
/// ------------------------------------------------------------

String playfairKeyToString(List<List<String>> key) {
  return key.expand((row) => row).join();
}

/// String halindeki anahtarı tekrar
/// 6x6 matrise çevirir.
List<List<String>> playfairKeyFromString(String data) {
  final expectedLength = kGridSize * kGridSize;

  if (data.length != expectedLength) {
    throw ArgumentError(
      'Anahtar metni $expectedLength karakter uzunluğunda olmalı, '
      'ancak ${data.length} karakter bulundu.',
    );
  }

  final chars = List.generate(data.length, (index) => data[index]);

  return List.generate(
    kGridSize,
    (row) => chars.sublist(row * kGridSize, (row + 1) * kGridSize),
  );
}

/// ------------------------------------------------------------
/// PLAYFAIR ŞİFRELEME / ŞİFRE ÇÖZME
/// ------------------------------------------------------------

class PlayfairCipher {
  PlayfairCipher(this.key) {
    final generator = PlayfairKeyGenerator();

    if (!generator.isValidKey(key)) {
      throw ArgumentError('Geçersiz Playfair anahtar matrisi.');
    }

    /// Her karakterin konumunu önceden kaydediyoruz.
    /// Böylece her şifrelemede matrisi baştan
    /// taramak zorunda kalmıyoruz.
    for (var row = 0; row < kGridSize; row++) {
      for (var column = 0; column < kGridSize; column++) {
        final character = key[row][column];

        _positions[character] = Point<int>(row, column);
      }
    }
  }

  final List<List<String>> key;

  final Map<String, Point<int>> _positions = {};

  /// Normal Playfair'de çoğunlukla X kullanılır.
  ///
  /// Bizim alfabemizde X olmadığı için dolgu
  /// karakteri olarak Ğ kullanıyoruz.
  static const String filler = 'Ğ';

  /// Eğer iki tane Ğ yan yana gelirse
  /// yine Ğ kullanamayacağımız için alternatif.
  static const String alternateFiller = ';';

  /// ----------------------------------------------------------
  /// METİN KONTROLÜ
  /// ----------------------------------------------------------

  String _prepareText(String text) {
    final normalized = normalizeTurkish(text);

    for (var i = 0; i < normalized.length; i++) {
      final char = normalized[i];

      if (!playfairAlphabet.contains(char)) {
        throw ArgumentError('Desteklenmeyen karakter: "$char"');
      }
    }

    return normalized;
  }

  /// Hangi dolgu karakterini kullanacağımızı belirler.
  String _getFiller(String character) {
    if (character == filler) {
      return alternateFiller;
    }

    return filler;
  }

  /// ----------------------------------------------------------
  /// METNİ İKİLİ GRUPLARA AYIRMA
  /// ----------------------------------------------------------

  List<List<String>> _createPairs(String text) {
    final chars = text.split('');

    final pairs = <List<String>>[];

    var index = 0;

    while (index < chars.length) {
      final first = chars[index];

      /// Son karakter tek başına kaldıysa
      /// yanına dolgu ekliyoruz.
      if (index + 1 >= chars.length) {
        pairs.add([first, _getFiller(first)]);

        index++;

        continue;
      }

      final second = chars[index + 1];

      /// Aynı iki karakter yan yanaysa
      /// Playfair kuralı gereği araya
      /// dolgu karakteri koyuyoruz.
      if (first == second) {
        pairs.add([first, _getFiller(first)]);

        /// İkinci karakter sonraki çiftte
        /// yeniden değerlendirilecek.
        index++;
      } else {
        pairs.add([first, second]);

        index += 2;
      }
    }

    return pairs;
  }

  /// ----------------------------------------------------------
  /// ŞİFRELEME
  /// ----------------------------------------------------------

  String encrypt(String plainText) {
    if (plainText.isEmpty) {
      return '';
    }

    final prepared = _prepareText(plainText);

    final pairs = _createPairs(prepared);

    final result = StringBuffer();

    for (final pair in pairs) {
      final first = pair[0];

      final second = pair[1];

      final firstPosition = _positions[first];

      final secondPosition = _positions[second];

      if (firstPosition == null || secondPosition == null) {
        throw StateError('Karakter matriste bulunamadı.');
      }

      final firstRow = firstPosition.x;

      final firstColumn = firstPosition.y;

      final secondRow = secondPosition.x;

      final secondColumn = secondPosition.y;

      /// ------------------------------------------------------
      /// KURAL 1:
      /// Aynı satırdaysa bir sağa kaydır.
      /// ------------------------------------------------------
      if (firstRow == secondRow) {
        final encryptedFirst = key[firstRow][(firstColumn + 1) % kGridSize];

        final encryptedSecond = key[secondRow][(secondColumn + 1) % kGridSize];

        result.write(encryptedFirst);

        result.write(encryptedSecond);
      }
      /// ------------------------------------------------------
      /// KURAL 2:
      /// Aynı sütundaysa bir aşağı kaydır.
      /// ------------------------------------------------------
      else if (firstColumn == secondColumn) {
        final encryptedFirst = key[(firstRow + 1) % kGridSize][firstColumn];

        final encryptedSecond = key[(secondRow + 1) % kGridSize][secondColumn];

        result.write(encryptedFirst);

        result.write(encryptedSecond);
      }
      /// ------------------------------------------------------
      /// KURAL 3:
      /// Aynı satır/sütunda değillerse
      /// dikdörtgen oluştururlar.
      ///
      /// Satır aynı kalır,
      /// sütunlar yer değiştirir.
      /// ------------------------------------------------------
      else {
        final encryptedFirst = key[firstRow][secondColumn];

        final encryptedSecond = key[secondRow][firstColumn];

        result.write(encryptedFirst);

        result.write(encryptedSecond);
      }
    }

    return result.toString();
  }

  /// ----------------------------------------------------------
  /// ŞİFRE ÇÖZME
  /// ----------------------------------------------------------

  String decrypt(String encryptedText) {
    if (encryptedText.isEmpty) {
      return '';
    }

    final prepared = _prepareText(encryptedText);

    /// Şifreli metin çift sayıda
    /// karakterden oluşmak zorunda.
    if (prepared.length.isOdd) {
      throw ArgumentError('Şifreli metnin karakter sayısı çift olmalıdır.');
    }

    final result = StringBuffer();

    for (var index = 0; index < prepared.length; index += 2) {
      final first = prepared[index];

      final second = prepared[index + 1];

      final firstPosition = _positions[first];

      final secondPosition = _positions[second];

      if (firstPosition == null || secondPosition == null) {
        throw StateError('Karakter matriste bulunamadı.');
      }

      final firstRow = firstPosition.x;

      final firstColumn = firstPosition.y;

      final secondRow = secondPosition.x;

      final secondColumn = secondPosition.y;

      /// ------------------------------------------------------
      /// ŞİFRE ÇÖZME KURAL 1:
      /// Aynı satırdaysa bir sola.
      /// ------------------------------------------------------
      if (firstRow == secondRow) {
        final decryptedFirst =
            key[firstRow][(firstColumn - 1 + kGridSize) % kGridSize];

        final decryptedSecond =
            key[secondRow][(secondColumn - 1 + kGridSize) % kGridSize];

        result.write(decryptedFirst);

        result.write(decryptedSecond);
      }
      /// ------------------------------------------------------
      /// ŞİFRE ÇÖZME KURAL 2:
      /// Aynı sütundaysa bir yukarı.
      /// ------------------------------------------------------
      else if (firstColumn == secondColumn) {
        final decryptedFirst =
            key[(firstRow - 1 + kGridSize) % kGridSize][firstColumn];

        final decryptedSecond =
            key[(secondRow - 1 + kGridSize) % kGridSize][secondColumn];

        result.write(decryptedFirst);

        result.write(decryptedSecond);
      }
      /// ------------------------------------------------------
      /// ŞİFRE ÇÖZME KURAL 3:
      /// Dikdörtgen durumunda şifreleme
      /// ile aynı işlem uygulanır.
      /// ------------------------------------------------------
      else {
        final decryptedFirst = key[firstRow][secondColumn];

        final decryptedSecond = key[secondRow][firstColumn];

        result.write(decryptedFirst);

        result.write(decryptedSecond);
      }
    }

    return result.toString();
  }
}
