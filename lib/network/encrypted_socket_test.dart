import '../crypto/playfair_cipher.dart';
import 'socket_service.dart';

Future<void> main() async {
  // Ortak Playfair anahtarı oluştur
  final generator = PlayfairKeyGenerator();
  final key = generator.generateKey();

  // Gönderen ve alıcı aynı anahtarı kullanacak
  final senderCipher = PlayfairCipher(key);
  final receiverCipher = PlayfairCipher(key);

  final server = SocketService();
  final client = SocketService();

  // ALICI
  await server.startServer(
    port: 5050,
    onMessage: (encryptedMessage) {
      print('Şifreli mesaj geldi: $encryptedMessage');

      final decryptedMessage =
          receiverCipher.decrypt(encryptedMessage);

      print('Çözülmüş mesaj: $decryptedMessage');
    },
  );

  // GÖNDEREN
  await client.connect(
    ipAddress: '127.0.0.1',
    port: 5050,
    onMessage: (message) {},
  );

  const message = 'MERHABA';

  print('Orijinal mesaj: $message');

  final encryptedMessage =
      senderCipher.encrypt(message);

  print('Şifrelenmiş mesaj: $encryptedMessage');

  client.sendMessage(encryptedMessage);
}