import 'dart:async';
import 'dart:io';

import 'package:flutter_application_1/crypto/playfair_cipher.dart';
import 'package:flutter_application_1/crypto/playfair_key_generator.dart';
import 'package:flutter_application_1/network/ws_client.dart';
import 'package:flutter_application_1/network/ws_server.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const timeout = Duration(seconds: 5);
  const address = '127.0.0.1';

  late ChatHost host;
  late int port;
  late Completer<void> firstConnected;
  late Completer<void> secondConnected;
  late Completer<String> hostReceived;
  late int clientCount;

  PlayfairCipher newCipher() =>
      PlayfairCipher(playfairKeyFromPassphrase('TRAKYA'));

  setUp(() async {
    firstConnected = Completer<void>();
    secondConnected = Completer<void>();
    hostReceived = Completer<String>();
    clientCount = 0;

    host = ChatHost(onConnectionChanged: (count) {
      clientCount = count;
      if (count == 1 && !firstConnected.isCompleted) {
        firstConnected.complete();
      }
      if (count == 2 && !secondConnected.isCompleted) {
        secondConnected.complete();
      }
    });
    addTearDown(host.close);

    await host.start(
      port: 0,
      onMessage: (message) {
        if (!hostReceived.isCompleted) hostReceived.complete(message);
      },
    );
    port = host.boundPort!;
  });

  Future<ChatClient> connectClient(void Function(String) onMessage) async {
    final client = ChatClient();
    addTearDown(client.close);
    await client.connect(host: address, port: port, onMessage: onMessage)
        .timeout(timeout);
    return client;
  }

  test('WebSocket istemcisi sunucuya baglanir', () async {
    final client = await connectClient((_) {});
    await firstConnected.future.timeout(timeout);
    expect(client.isConnected, isTrue);
    expect(host.isConnected, isTrue);
    expect(clientCount, 1);
  });

  test('Istemciden sunucuya sifreli mesaj eksiksiz ulasir', () async {
    final client = await connectClient((_) {});
    await firstConnected.future.timeout(timeout);

    const original = 'MERHABA';
    final encrypted = newCipher().encrypt(original);
    client.sendMessage(encrypted);

    final received = await hostReceived.future.timeout(timeout);
    expect(received, equals(encrypted));
    expect(newCipher().decrypt(received), equals(original));
  });

  test('Sunucudan istemciye sifreli mesaj eksiksiz ulasir', () async {
    final clientReceived = Completer<String>();
    await connectClient((message) {
      if (!clientReceived.isCompleted) clientReceived.complete(message);
    });
    await firstConnected.future.timeout(timeout);

    const original = 'ŞİFRE; Ğ.';
    final encrypted = newCipher().encrypt(original);
    host.sendMessage(encrypted);

    final received = await clientReceived.future.timeout(timeout);
    expect(received, equals(encrypted));
    expect(newCipher().decrypt(received), equals(original));
  });

  test('Iki istemci arasinda cift yonlu mesaj aktarilir', () async {
    final aReceived = Completer<String>();
    final bReceived = Completer<String>();
    final a = await connectClient((message) {
      if (!aReceived.isCompleted) aReceived.complete(message);
    });
    final b = await connectClient((message) {
      if (!bReceived.isCompleted) bReceived.complete(message);
    });
    await secondConnected.future.timeout(timeout);

    const messageAB = 'MERHABA';
    const messageBA = 'BASSET';
    final encryptedAB = newCipher().encrypt(messageAB);
    final encryptedBA = newCipher().encrypt(messageBA);

    a.sendMessage(encryptedAB);
    final receivedB = await bReceived.future.timeout(timeout);
    expect(receivedB, equals(encryptedAB));
    expect(newCipher().decrypt(receivedB), equals(messageAB));

    b.sendMessage(encryptedBA);
    final receivedA = await aReceived.future.timeout(timeout);
    expect(receivedA, equals(encryptedBA));
    expect(newCipher().decrypt(receivedA), equals(messageBA));
  });

  test('Ucuncu istemci reddedilir', () async {
    await connectClient((_) {});
    await connectClient((_) {});
    await secondConnected.future.timeout(timeout);

    await expectLater(
      WebSocket.connect('ws://$address:$port/ws')
          .then((socket) => socket.close())
          .timeout(timeout),
      throwsA(isA<WebSocketException>()),
    );
    expect(clientCount, 2);
  });
}
