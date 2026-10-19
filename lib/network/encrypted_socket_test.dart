import 'dart:async';
import 'dart:io';

import 'package:flutter_application_1/crypto/playfair_key_generator.dart';

import '../crypto/playfair_cipher.dart';
import 'socket_service.dart';

/// Şifreleme + soket akışını tek başına dener:
/// gönderen şifreler, TCP ile iletir, alıcı çözer ve sonucu karşılaştırır.
Future<void> main() async {
  // Ortak Playfair anahtarı oluştur
  final generator = PlayfairKeyGenerator();
  final key = generator.generateKey();

  // Gönderen ve alıcı aynı anahtarı kullanacak
  final senderCipher = PlayfairCipher(key);
  final receiverCipher = PlayfairCipher(key);

  final server = SocketService();
  final client = SocketService();

  const message = 'MERHABA';

  // Alıcının çözdüğü mesaj buraya düşer.
  final received = Completer<String>();

  // ALICI
  await server.startServer(
    port: 5050,
    onMessage: (encryptedMessage) {
      print('Şifreli mesaj geldi: $encryptedMessage');
      received.complete(receiverCipher.decrypt(encryptedMessage));
    },
  );

  // GÖNDEREN
  await client.connect(
    ipAddress: '127.0.0.1',
    port: 5050,
    onMessage: (_) {},
  );

  final encryptedMessage = senderCipher.encrypt(message);
  print('Orijinal mesaj: $message');
  print('Şifrelenmiş mesaj: $encryptedMessage');

  client.sendMessage(encryptedMessage);

  final decryptedMessage =
      await received.future.timeout(const Duration(seconds: 5));
  print('Çözülmüş mesaj: $decryptedMessage');

  // Playfair dolgu karakteri (Ğ) tek sayıda harfli metinlerde sona eklenir.
  final ok = decryptedMessage.startsWith(message);
  print(ok ? 'SONUÇ: BAŞARILI' : 'SONUÇ: BAŞARISIZ');

  await client.close();
  await server.close();

  exit(ok ? 0 : 1);
}
