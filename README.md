# Secure LAN Messenger

Yerel ağ (LAN) üzerinden **Playfair şifrelemesi** ile mesajlaşan bir Flutter uygulaması. Bitirme projesi kapsamında geliştirilmektedir.

İki cihaz aynı ortak parolayı girer. Parola, ikisinde de aynı 6x6 Playfair anahtar karesini üretir. Mesajlar gönderilmeden önce şifrelenir, TCP soketi üzerinden satır olarak iletilir ve karşı tarafta aynı anahtarla çözülür.

## Özellikler

- **Türkçe uyumlu Playfair şifresi**: 29 Türkçe harf + 7 noktalama karakteri (`boşluk . , ! ? : ;`) ile tam dolu 6x6 anahtar karesi.
- **Parolayla anahtar üretimi**: Aynı parola her cihazda aynı anahtar karesini üretir (anahtar kelime yöntemi).
- **Sunucu / istemci modu**: Bir cihaz "Sunucu ol" ile 5050 portunu dinler, diğeri IP adresini girerek bağlanır.
- **Sohbet ekranı**: Her mesaj hem düz metin hem şifreli haliyle listelenir; bağlantı durumu canlı gösterilir.
- **TCP soket iletişimi**: Kopan bağlantılar güvenli şekilde temizlenir, birden fazla istemci bağlanabilir.

## Proje Yapısı

```
lib/
├── main.dart                         # Uygulama girişi (LoginScreen'i açar)
├── crypto/
│   ├── playfair_key_generator.dart   # Alfabe, anahtar üretimi (rastgele ve parolayla), string dönüşümleri
│   └── playfair_cipher.dart          # Şifreleme ve şifre çözme
├── network/
│   ├── socket_service.dart           # TCP sunucu/istemci, mesaj gönderme/alma, bağlantı bildirimi
│   └── encrypted_socket_test.dart    # Arayüz olmadan çalışan uçtan uca deneme betiği
└── screens/
    ├── login_screen.dart             # Kullanıcı adı, mod (sunucu/istemci), IP ve parola girişi
    └── chat_screen.dart              # Bağlantıyı kurar, mesajları şifreler/çözer ve listeler
test/
├── playfair_key_generator_test.dart  # Anahtar üretici ve parola anahtarı testleri
└── widget_test.dart                  # Giriş ekranı testleri
```

## Playfair Uygulaması

Anahtar karesi, `playfairAlphabet` içindeki 36 karakterin her birini tam bir kez içerir:

```
A B C Ç D E F G Ğ H I İ J K L M N O Ö P R S Ş T U Ü V Y Z   ␣ . , ! ? : ;
```

Q, W ve X alfabede yoktur; bu karakterleri içeren metinler `ArgumentError` fırlatır.

**Anahtar üretimi**
- **Rastgele:** `PlayfairKeyGenerator().generateKey()` alfabeyi `Random.secure()` ile karıştırır.
- **Parolayla:** `playfairKeyFromPassphrase(parola)` parolanın harflerini tekrarsız olarak karenin başına yazar, kalan karakterleri alfabe sırasıyla doldurur. Aynı parola her zaman aynı kareyi verir. Büyük/küçük harf ve Türkçe `i/ı` normalizasyonu uygulanır.

**Metin hazırlama**
- Metin büyük harfe çevrilir; Türkçe `i → İ` ve `ı → I` dönüşümü doğru yapılır.
- Alfabe dışı her karakter hata verir.

**İkili gruplar**
- Yan yana iki aynı karakter gelirse araya dolgu karakteri `Ğ` eklenir.
- Metin tek sayıda karakterle biterse sona dolgu eklenir.
- Dolgulanan karakter zaten `Ğ` ise yedek dolgu `;` kullanılır.

**Dönüşüm kuralları** (şifrelemede +1, çözmede −1)
1. Aynı satır → her harf bir sağdaki (çözmede soldaki) harfle değişir.
2. Aynı sütun → her harf bir alttaki (çözmede üstteki) harfle değişir.
3. Dikdörtgen → harfler birbirinin sütununa geçer.

> Not: Şifre çözme dolgu karakterlerini kaldırmaz; çözülmüş metinde `Ğ` / `;` görülebilir. Örneğin `MERHABA` → `MERHABAĞ`.

### Kullanım örneği

```dart
import 'package:flutter_application_1/crypto/playfair_cipher.dart';
import 'package:flutter_application_1/crypto/playfair_key_generator.dart';

// İki cihaz aynı parolayla aynı anahtarı elde eder.
final key = playfairKeyFromPassphrase('TRAKYA');
final cipher = PlayfairCipher(key);

final encrypted = cipher.encrypt('Merhaba dünya!');
final decrypted = cipher.decrypt(encrypted);
```

## Kurulum

**Gereksinimler**: Flutter SDK (Dart `^3.13.5`).

```bash
flutter pub get
flutter run -d windows     # veya: -d macos, -d linux
```

> Web hedefi desteklenmez: `dart:io` soketleri tarayıcıda çalışmaz.

## Kullanım

Uygulama tek bir bilgisayarda iki pencere ile, ya da iki farklı bilgisayarda çalıştırılabilir.

**Tek bilgisayarda deneme**

1. `flutter build windows` ile derleyin ve `flutter_application_1.exe` dosyasını iki kez açın. (Aynı komutu ikinci kez çalıştırmak derleme kilidi yüzünden çalışmayabilir.)
2. **Birinci pencere (sunucu):** Kullanıcı adı girin, "Sunucu ol" anahtarını açın, parolayı yazın ve "Sohbete Katıl"a basın. Durum "karşı tarafın bağlanması bekleniyor" olmalı.
3. **İkinci pencere (istemci):** Başka bir kullanıcı adı girin, "Sunucu ol" kapalı kalsın, IP olarak `127.0.0.1` yazın, aynı parolayı girin ve "Sohbete Katıl"a basın. İki pencerede de "Bağlı (1 karşı taraf)" yazmalı.

**İki bilgisayarda**

1. Sunucu olacak bilgisayarda `ipconfig` ile IPv4 adresini öğrenin.
2. İstemci bilgisayarda "Sunucu ol"u kapalı bırakın ve bu adresi yazın.
3. Sunucu bilgisayarın Güvenlik Duvarı'nın **5050** portuna izin verdiğinden emin olun.
4. İki tarafta parola birebir aynı olmalı.

### Arayüz olmadan deneme

Şifreleme ve soket akışını konsoldan denemek için:

```bash
dart run lib/network/encrypted_socket_test.dart
```

Betik 5050 portunda sunucu açar, `MERHABA` mesajını şifreleyip gönderir, karşı tarafta çözer ve `SONUÇ: BAŞARILI` yazarak kapanır (başarısızlıkta çıkış kodu `1`).

## Testler

```bash
flutter test
```

- `playfair_key_generator_test.dart`: alfabe boyutu, rastgele ve parola anahtarlarının geçerliliği, tekrarlanabilirlik, normalizasyon, string dönüşümleri ve iki taraf arasında çözme.
- `widget_test.dart`: giriş ekranının açılması ve boş alanlarla giriş yapılamaması.

## Bilinen Sınırlar / Yapılacaklar

- [ ] Kullanıcı adı ağ üzerinden gönderilmiyor; yalnızca kendi ekranında görünüyor.
- [ ] Bağlantıyı bir taraf açar, diğeri bekler. İki tarafın da aynı anda sunucu olması desteklenmiyor.
- [ ] Şifre çözmede dolgu karakterleri (`Ğ`, `;`) temizlenmiyor.
- [ ] `PlayfairCipher` için doğrudan birim testleri yok; yalnızca parola anahtarıyla iki taraf arası çözme testi var.
- [ ] Parola ekranda düz metin olarak görünüyor.

> Playfair klasik bir şifredir ve günümüz saldırılarına karşı güvenli değildir; bu proje eğitim amaçlıdır.
