import 'package:flutter/material.dart';
import 'package:flutter_application_1/crypto/playfair_cipher.dart';
import 'package:flutter_application_1/crypto/playfair_key_generator.dart';
import 'package:flutter_application_1/network/fake_connection.dart';
import 'package:flutter_application_1/protocol/message.dart';
import 'package:flutter_application_1/screens/chat_controller.dart';
import 'package:flutter_application_1/screens/dm_screen.dart';
import 'package:flutter_application_1/screens/lobby_screen.dart';
import 'package:flutter_application_1/screens/room_screen.dart';
import 'package:flutter_test/flutter_test.dart';

/// Lobiyi açar ve 'ali' olarak bağlanır.
Future<ChatController> openLobby(WidgetTester tester) async {
  final fake = FakeConnection(fakeUsers: ['ayşe']);
  final chat = ChatController(connection: fake);

  await tester.pumpWidget(MaterialApp(home: LobbyScreen(controller: chat)));
  await tester.runAsync(
    () => chat.connect(host: '127.0.0.1', username: 'ali'),
  );
  await tester.pump();
  await tester.pump();

  return chat;
}

void main() {
  testWidgets('lobi: odaya otomatik girilmez, seçenekler listelenir', (
    tester,
  ) async {
    final chat = await openLobby(tester);

    // Asıl beklenti: program açılınca doğrudan odaya girilmiyor.
    expect(find.byType(RoomScreen), findsNothing);
    expect(find.text('Oda'), findsOneWidget);
    expect(find.text('ayşe'), findsOneWidget);
    expect(find.text('Bağlı · 1 kişi daha çevrimiçi'), findsOneWidget);

    await tester.tap(find.text('Oda'));
    await tester.pumpAndSettle();

    expect(find.byType(RoomScreen), findsOneWidget);
    expect(chat.isConnected, isTrue);
  });

  testWidgets('lobi: kişiye dokununca özel sohbet açılır', (tester) async {
    await openLobby(tester);

    await tester.tap(find.text('ayşe'));
    await tester.pumpAndSettle();

    expect(find.byType(DmScreen), findsOneWidget);
    expect(find.text('ayşe ile henüz mesaj yok.'), findsOneWidget);
  });

  testWidgets('lobi: okunmamış oda mesajı rozetle gösterilir', (tester) async {
    final cipher = PlayfairCipher(playfairKeyFromPassphrase(kSharedPassphrase));
    final chat = await openLobby(tester);
    final fake = chat.connection as FakeConnection;

    expect(chat.roomUnread, 0);

    // Lobideyken oda mesajı gelirse birikir (protokolde odadan çıkmak yoktur).
    await tester.runAsync(() async {
      fake.simulateIncoming(
        ChatMessage.room(from: 'ayşe', encryptedBody: cipher.encrypt('SELAM')),
      );
      await Future<void>.delayed(Duration.zero);
    });
    await tester.pump();

    expect(chat.roomUnread, 1);
    expect(
      find.descendant(of: find.byType(Badge), matching: find.text('1')),
      findsOneWidget,
    );

    // Odaya girilince sayaç sıfırlanır.
    await tester.tap(find.text('Oda'));
    await tester.pumpAndSettle();

    expect(chat.roomUnread, 0);
  });

  testWidgets('alınmış adla girilince lobi kapanır', (tester) async {
    final fake = FakeConnection(takenNames: {'ali'});
    final chat = ChatController(connection: fake);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => LobbyScreen(controller: chat),
                ),
              ),
              child: const Text('giriş'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('giriş'));
    await tester.pumpAndSettle();
    expect(find.byType(LobbyScreen), findsOneWidget);

    await tester.runAsync(
      () => chat.connect(host: '127.0.0.1', username: 'ali'),
    );
    await tester.pump();
    await tester.pumpAndSettle();

    expect(find.byType(LobbyScreen), findsNothing);
    expect(
      find.text('Bu kullanıcı adı başka biri tarafından kullanılıyor.'),
      findsOneWidget,
    );
  });
}
