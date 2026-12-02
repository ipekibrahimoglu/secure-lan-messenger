import 'package:flutter/material.dart';
import 'package:flutter_application_1/network/fake_connection.dart';
import 'package:flutter_application_1/protocol/message.dart';
import 'package:flutter_application_1/screens/chat_controller.dart';
import 'package:flutter_application_1/screens/room_screen.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('oda: kullanıcılar görünür, mesaj gider, özel sohbet açılır', (
    tester,
  ) async {
    // Geniş ekran: çevrimiçi listesi sağda sabit görünür.
    tester.view.physicalSize = const Size(1200, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final fake = FakeConnection(fakeUsers: ['ayşe']);
    final chat = ChatController(connection: fake);
    await tester.pumpWidget(MaterialApp(home: RoomScreen(controller: chat)));

    await tester.runAsync(
      () => chat.connect(host: '127.0.0.1', username: 'ali'),
    );
    await tester.pump();
    await tester.pump();

    expect(find.text('ayşe'), findsOneWidget);
    expect(find.text('Çevrimiçi (1)'), findsOneWidget);

    // Oda mesajı
    await tester.enterText(find.byType(TextField), 'Merhaba');
    await tester.tap(find.byTooltip('Şifrele ve Gönder'));
    await tester.pump();

    expect(find.text('MERHABA'), findsOneWidget);
    expect(fake.sent.single.type, MessageType.room);

    // Özel sohbet
    await tester.tap(find.text('ayşe'));
    await tester.pumpAndSettle();

    expect(find.text('ayşe ile henüz mesaj yok.'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'Selam');
    await tester.tap(find.byTooltip('Şifrele ve Gönder'));
    await tester.pump();
    await tester.pump();

    expect(fake.sent.last.type, MessageType.dm);
    expect(fake.sent.last.to, 'ayşe');
    expect(find.text('SELAM'), findsOneWidget); // kendi mesajım düz metin
  });

  testWidgets('alınmış adla girilince oda ekranı kapanır', (tester) async {
    final fake = FakeConnection(takenNames: {'ali'});
    final chat = ChatController(connection: fake);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => RoomScreen(controller: chat)),
              ),
              child: const Text('giriş'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('giriş'));
    await tester.pumpAndSettle();
    expect(find.byType(RoomScreen), findsOneWidget);

    await tester.runAsync(
      () => chat.connect(host: '127.0.0.1', username: 'ali'),
    );
    await tester.pump();
    await tester.pumpAndSettle();

    expect(find.byType(RoomScreen), findsNothing);
    expect(
      find.text('Bu kullanıcı adı başka biri tarafından kullanılıyor.'),
      findsOneWidget,
    );
  });
}
