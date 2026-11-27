# Secure LAN Messenger

Yerel ağ (LAN) üzerinde, **Playfair şifrelemesi** ile çalışan bir mesajlaşma uygulaması. Bitirme projesi kapsamında geliştirilmektedir.

Sunucu, sunumu yapan kişinin bilgisayarında çalışır. Aynı ağdaki iki istemci (masaüstü uygulaması ya da tarayıcı) bu sunucu üzerinden birbirine şifreli mesaj gönderir. Herkes aynı ortak parolayı girer; parola her tarafta aynı 6x6 Playfair anahtar karesini üretir.

## Özellikler

- **Türkçe uyumlu Playfair şifresi**: 29 Türkçe harf + 7 noktalama karakteri (`boşluk . , ! ? : ;`) ile tam dolu 6x6 anahtar karesi.
- **Parolayla anahtar üretimi**: Aynı parola her cihazda aynı anahtar karesini üretir (anahtar kelime yöntemi).
- **Sunucu (masaüstü)**: "Sunucu ol" ile başlatılır. Web arayüzünü sunar ve WebSocket bağlantılarını kabul eder.
- **İstemci (masaüstü ve tarayıcı)**: Sunucunun IP adresine bağlanır. Tarayıcıda uygulama kurmadan kullanılabilir.
- **İki istemci, sunucu üzerinden aktarma**: Bir istemcinin mesajı sunucu tarafından diğer istemciye iletilir. Üçüncü bağlantı reddedilir.
- **Sohbet ekranı**: Her mesaj düz metin ve şifreli haliyle listelenir; bağlantı durumu gösterilir.

## Mimari

```
 İstemci (tarayıcı veya masaüstü) ──WebSocket──┐
                                               ├── Sunucu (masaüstü uygulaması, port 5050)
 İstemci (tarayıcı veya masaüstü) ──WebSocket──┘        ├─ /     → web arayüzü (build/web)
                                                        └─ /ws  → mesaj aktarma
```

- Sunucu, `/` adresinde web arayüzünü dosya olarak sunar; tarayıcı bu sayede uygulamayı açar.
- Mesajlar `/ws` adresinde WebSocket üzerinden taşınır. Sunucu mesajı yalnızca iletir; şifreyi kendisi çözmez.

## Proje Yapısı

```
lib/
├── main.dart                         # Uygulama girişi (LoginScreen'i açar)
├── crypto/
│   ├── playfair_key_generator.dart   # Alfabe, anahtar üretimi (rastgele ve parolayla), string dönüşümleri
│   └── playfair_cipher.dart          # Şifreleme ve şifre çözme
├── network/
│   ├── chat_transport.dart           # Sunucu ve istemci için ortak arayüz
│   ├── chat_host.dart                # Masaüstünde ws_server.dart, web'de ws_server_stub.dart seçer
│   ├── ws_server.dart                # Masaüstü sunucu: web dosyalarını sunar, /ws üzerinden aktarır
│   ├── ws_server_stub.dart           # Web derlemesi için yer tutucu sunucu sınıfı
│   ├── ws_client.dart                # WebSocket istemcisi (masaüstü ve web)
│   ├── socket_service.dart           # Eski TCP katmanı (sohbet ekranı kullanmıyor)
│   ├── encrypted_socket_test.dart    # TCP ile uçtan uca deneme betiği
│   └── relay_test.dart               # TCP aktarma ve istemci sınırı betiği
└── screens/
    ├── login_screen.dart             # Kullanıcı adı, IP ve parola girişi; "Sunucu ol" yalnızca masaüstünde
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
flutter run -d windows     # masaüstü uygulaması (sunucu olabilir)
flutter build web          # web arayüzünü build/web klasörüne üretir
```

> Sunucu, web arayüzünü `build/web` klasöründen okur. Bu yüzden masaüstü uygulamasını proje kök klasöründen çalıştırın ve tarayıcıda göstermek istiyorsanız önce `flutter build web` komutunu çalıştırın.

## Kullanım

**1. Sunucuyu başlatın (masaüstü uygulaması)**
1. Kullanıcı adınızı girin.
2. "Sunucu ol" anahtarını açın.
3. Ortak parolayı yazın (örneğin `TRAKYA`) ve "Sohbete Katıl"a basın.
4. Durum "Karşı tarafın bağlanması bekleniyor" olmalı.

**2. Sunucunun adresini öğrenin**
- Aynı bilgisayardan deniyorsanız adres `127.0.0.1`.
- Başka cihazlardan bağlanacaksanız PowerShell'de `ipconfig` yazın ve IPv4 adresine bakın (örneğin `192.168.1.20`).

**3. İstemciyi bağlayın**
- **Tarayıcıdan:** `http://<sunucu-IP>:5050` adresini açın. "Sunucu ol" görünmez; IP alanına sunucu adresini, ortak parolayı girip "Sohbete Katıl"a basın.
- **Masaüstü uygulamasından:** "Sunucu ol" kapalı kalsın, IP alanına sunucu adresini girin.

**Ağ gereksinimleri**
- Tüm cihazlar aynı Wi-Fi ağında olmalı (ya da sunucu bilgisayarın mobil hotspot'una bağlanmalılar).
- Windows güvenlik duvarı, 5050 portu için "Özel ağlar" izni istediğinde onay verin.
- Parolalar birebir aynı olmalı.

### Konsoldan testler

```bash
flutter test                                  # birim ve widget testleri
dart run lib/network/encrypted_socket_test.dart  # TCP ile şifreli mesaj gidiş-dönüşü
dart run lib/network/relay_test.dart             # TCP ile sunucu aktarması ve istemci sınırı
```

`encrypted_socket_test.dart` ve `relay_test.dart` eski TCP katmanını (`socket_service.dart`) test eder. Sohbet ekranı artık WebSocket kullandığı için bu betikler arayüzdeki akışın birebir testi değildir.

## Testler

- `playfair_key_generator_test.dart`: alfabe boyutu, rastgele ve parola anahtarlarının geçerliliği, tekrarlanabilirlik, normalizasyon, string dönüşümleri ve iki taraf arasında çözme.
- `widget_test.dart`: giriş ekranının açılması ve boş alanlarla giriş yapılamaması.

## Bilinen Sınırlar / Yapılacaklar

- [ ] Kullanıcı adı karşı tarafa iletilmiyor; sohbette yalnızca "Ben" ve "Karşı taraf" olarak ayrılıyor.
- [ ] En fazla 2 istemci destekleniyor.
- [ ] Ortak parola herkeste aynı olduğu için sunucu da mesajları çözebilir.
- [ ] Yalnızca yerel ağda çalışır; HTTPS / `wss://` yok.
- [ ] Tarayıcıdan bağlanırken sunucu IP'si elle yazılıyor.
- [ ] WebSocket akışının uçtan uca otomatik testi yok.
- [ ] Şifre çözmede dolgu karakterleri (`Ğ`, `;`) temizlenmiyor.
- [ ] `PlayfairCipher` için doğrudan birim testleri yok.
- [ ] Parola ekranda düz metin olarak görünüyor.

> Playfair klasik bir şifredir ve günümüz saldırılarına karşı güvenli değildir; bu proje eğitim amaçlıdır.
