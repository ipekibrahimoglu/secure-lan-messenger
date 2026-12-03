import 'dart:math';

/// Playfair anahtar karesinin (key square) boyutu (6x6 = 36 hücre).
const int kGridSize = 6;

/// Türkçe alfabedeki 29 harf (Q, W, X yok; Ç, Ğ, I, İ, Ö, Ş, Ü var).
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

/// Anahtar karesine eklenen 7 ekstra noktalama karakteri: boşluk, nokta, virgül, ünlem, soru işareti, iki nokta üst üste, noktalı virgül.
const List<String> extraPunctuation = [' ', '.', ',', '!', '?', ':', ';'];

/// Playfair şifrelemesinde kullanılan tam karakter kümesi: 29 Türkçe harf + 7 noktalama karakteri = 36 karakter (6x6 ızgarayı tam doldurur).
final List<String> playfairAlphabet = [...turkishLetters, ...extraPunctuation];

/// Playfair şifreleme/şifre çözme için rastlantısal 6x6 secret key karesi (key square) üreten, her karakterin ızgarada tam bir kez bulunduğu bir permütasyon üreten sınıf.
// tekrarlanabilir sabit sayılar da verilebilir, Random.secure() ile farklı da üretilebilir
class PlayfairKeyGenerator {
  PlayfairKeyGenerator({Random? random}) : _random = random ?? Random.secure();

  final Random _random;

  /// [playfairAlphabet] içindeki 36 karakteri rastgele karıştırıp 6x6'lık bir secret key karesi ('List<List<String>>') olarak döndürür.
  List<List<String>> generateKey() {
    final shuffled = List<String>.from(playfairAlphabet)..shuffle(_random);

    return List.generate(
      kGridSize,
      (row) => shuffled.sublist(row * kGridSize, (row + 1) * kGridSize),
    );
  }

  /// Verilen anahtar karesinin 6x6 boyutunda olup [playfairAlphabet] içindeki 36 karakterin her birini tam olarak bir kez içerdiğini kontrol eder.
  bool isValidKey(List<List<String>> grid) {
    if (grid.length != kGridSize) return false;
    for (final row in grid) {
      if (row.length != kGridSize) return false;
    }

    final flattened = grid.expand((row) => row).toList();
    if (flattened.length != playfairAlphabet.length) return false;

    final expected = Set<String>.from(playfairAlphabet);
    final actual = Set<String>.from(flattened);
    return flattened.length == actual.length &&
        expected.length == actual.length &&
        expected.containsAll(actual);
  }

  /// Verilen karakterin anahtar karesindeki (satır, sütun) konumunu döndürür, karakter karede bulunamazsa `null` döner.
  Point<int>? positionOf(List<List<String>> grid, String char) {
    final upper = char.toUpperCase();
    for (var row = 0; row < grid.length; row++) {
      for (var col = 0; col < grid[row].length; col++) {
        if (grid[row][col] == upper) {
          return Point<int>(row, col); // Point<> dart:math'e ait bir yapı
        }
      }
    }
    return null;
  }
}

/// Şifreleme öncesi metni normalleştirir: Türkçe i/ı dönüşümü yapılır ve metin büyük harfe çevrilir.
String normalizePlayfairText(String text) {
  return text.replaceAll('i', 'İ').replaceAll('ı', 'I').toUpperCase();
}

/// Verilen parolayla tekrarlanabilir bir anahtar karesi üretir (Playfair anahtar kelime yöntemi).
/// Parolanın harfleri tekrarsız ve sırasıyla karenin başına yazılır, kalan karakterler alfabe sırasıyla doldurulur.
/// Aynı parola her zaman aynı kareyi verir; böylece iki cihaz aynı parolayla aynı anahtara ulaşır.
List<List<String>> playfairKeyFromPassphrase(String passphrase) {
  final order = <String>[];

  for (final char in normalizePlayfairText(passphrase).split('')) {
    if (!playfairAlphabet.contains(char)) {
      throw ArgumentError('Parolada desteklenmeyen karakter: "$char"');
    }
    if (!order.contains(char)) {
      order.add(char);
    }
  }

  for (final char in playfairAlphabet) {
    if (!order.contains(char)) {
      order.add(char);
    }
  }

  return List.generate(
    kGridSize,
    (row) => order.sublist(row * kGridSize, (row + 1) * kGridSize),
  );
}

/// Üretilen anahtar karesini saklama/aktarma amacıyla, ayraç kullanmadan (çünkü ayraç karakterleri de alfabede yer alabilir) satır satır düz metne çevirir.
String playfairKeyToString(List<List<String>> key) {
  return key.expand((row) => row).join();
}

/// [playfairKeyToString] ile üretilmiş düz metin anahtarı tekrar 6x6 karakter karesine çevirir; girdinin tam olarak [kGridSize] * [kGridSize] karakter uzunluğunda olması beklenir.
List<List<String>> playfairKeyFromString(String data) {
  final expectedLength = kGridSize * kGridSize;
  if (data.length != expectedLength) {
    throw ArgumentError(
      'Anahtar metni $expectedLength karakter uzunluğunda olmalı, '
      'ancak ${data.length} karakter bulundu.',
    );
  }

  final chars = List.generate(data.length, (i) => data[i]);
  return List.generate(
    kGridSize,
    (row) => chars.sublist(row * kGridSize, (row + 1) * kGridSize),
  );
}
