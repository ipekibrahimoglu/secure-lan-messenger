import 'dart:async';
import 'dart:io';

import 'package:flutter_application_1/crypto/playfair_key_generator.dart';

import '../crypto/playfair_cipher.dart';
import 'socket_service.dart';

/// Sunucu aktarmasını (relay) arayüz olmadan dener:
/// iki istemci sunucu üzerinden birbirine şifreli mesaj gönderir.
/// Ayrıca üçüncü bir istemcinin reddedildiğini kontrol eder.
Future<void> main() async {
  const port = 5051;
  const message = 'MERHABA';

  // Her iki istemci de aynı parolayla aynı anahtarı kullanır.
  final cipher = PlayfairCipher(playfairKeyFromPassphrase('TRAKYA'));

  // Sunucuya bağlı istemci sayısını takip eder.
  var serverClientCount = 0;
  final twoConnected = Completer<void>();

  final server = SocketService(
    onConnectionChanged: (count) {
      serverClientCount = count;
      if (count == kMaxClients && !twoConnected.isCompleted) {
        twoConnected.complete();
      }
    },
  );
  await server.startServer(port: port, onMessage: (_) {});

  // Her istemcinin aldığı ilk mesaj burada tutulur.
  final aReceived = Completer<String>();
  final bReceived = Completer<String>();

  final clientA = SocketService();
  final clientB = SocketService();

  await clientA.connect(
    ipAddress: '127.0.0.1',
    port: port,
    onMessage: (encrypted) {
      if (!aReceived.isCompleted) aReceived.complete(encrypted);
    },
  );
  await clientB.connect(
    ipAddress: '127.0.0.1',
    port: port,
    onMessage: (encrypted) {
      if (!bReceived.isCompleted) bReceived.complete(encrypted);
    },
  );

  await twoConnected.future.timeout(const Duration(seconds: 5));

  // A -> sunucu -> B
  clientA.sendMessage(cipher.encrypt(message));
  final abOk = cipher
      .decrypt(await bReceived.future.timeout(const Duration(seconds: 5)))
      .startsWith(message);
  print('A -> B: ${abOk ? 'BAŞARILI' : 'BAŞARISIZ'}');

  // B -> sunucu -> A
  clientB.sendMessage(cipher.encrypt(message));
  final baOk = cipher
      .decrypt(await aReceived.future.timeout(const Duration(seconds: 5)))
      .startsWith(message);
  print('B -> A: ${baOk ? 'BAŞARILI' : 'BAŞARISIZ'}');

  // Üçüncü istemci reddedilmeli; sunucudaki sayı 2'de kalmalı.
  final clientC = SocketService();
  try {
    await clientC.connect(
      ipAddress: '127.0.0.1',
      port: port,
      onMessage: (_) {},
    );
  } catch (_) {
    // Bağlantı hiç kurulamadıysa da reddedilmiş sayılır.
  }
  await Future<void>.delayed(const Duration(milliseconds: 300));
  final capOk = serverClientCount == kMaxClients;
  print('Üçüncü istemci sınırı: ${capOk ? 'BAŞARILI' : 'BAŞARISIZ'}');

  await clientC.close();
  await clientA.close();
  await clientB.close();
  await server.close();

  final ok = abOk && baOk && capOk;
  print(ok ? 'SONUÇ: BAŞARILI' : 'SONUÇ: BAŞARISIZ');

  // Çıkış kodu, betiğin başarısını gösterir.
  exit(ok ? 0 : 1);
}
