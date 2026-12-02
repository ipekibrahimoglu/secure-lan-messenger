import 'package:flutter_application_1/crypto/playfair_cipher.dart';
import 'package:flutter_application_1/crypto/playfair_key_generator.dart';
import 'package:flutter_application_1/network/fake_connection.dart';
import 'package:flutter_application_1/protocol/message.dart';
import 'package:flutter_application_1/screens/chat_controller.dart';
import 'package:flutter_test/flutter_test.dart';

// Sahte bağlantının yayınladığı mesajların işlenmesini bekler.
Future<void> settle() => Future<void>.delayed(Duration.zero);

void main() {
  final cipher = PlayfairCipher(playfairKeyFromPassphrase(kSharedPassphrase));

  late FakeConnection fake;
  late ChatController chat;

  setUp(() async {
    fake = FakeConnection(fakeUsers: ['ayşe', 'mehmet']);
    chat = ChatController(connection: fake);
    await chat.connect(host: '127.0.0.1', username: 'ali');
    await settle();
  });

  tearDown(() => chat.dispose());

  test('bağlanınca kullanıcı listesi gelir (kendim hariç)', () {
    expect(chat.isConnected, isTrue);
    expect(chat.users, ['ayşe', 'mehmet']);
  });

  test('oda mesajı şifreli gider, listeye düz metinle eklenir', () {
    chat.sendRoom('Merhaba oda');
    final sent = fake.sent.single;
    expect(sent.type, MessageType.room);
    expect(sent.body, cipher.encrypt('Merhaba oda'));
    expect(chat.roomEntries.single.plain, 'MERHABA ODA');
  });

  test('gelen oda mesajı ortak anahtarla çözülür', () async {
    fake.simulateIncoming(
      ChatMessage.room(from: 'ayşe', encryptedBody: cipher.encrypt('SELAM')),
    );
    await settle();
    expect(chat.roomEntries.single.from, 'ayşe');
    expect(chat.roomEntries.single.plain, 'SELAM');
  });

  test('özel mesaj yalnızca alıcıya gider, yankı geri gelip çözülür', () async {
    chat.sendDm('ayşe', 'Nasılsın?');
    await settle();

    expect(fake.sent.single.type, MessageType.dm);
    expect(fake.sent.single.to, 'ayşe');
    final entries = chat.dmEntries('ayşe');
    expect(entries.length, 2);
    expect(entries.last.mine, isFalse);
    expect(entries.last.plain, 'NASILSIN?');
    expect(chat.dmEntries('mehmet'), isEmpty);

    expect(chat.unreadCount('ayşe'), 1);
    chat.markRead('ayşe');
    expect(chat.unreadCount('ayşe'), 0);
  });

  test('ayrılan kullanıcı listeden çıkar', () async {
    fake.simulateLeave('mehmet');
    await settle();
    expect(chat.users, ['ayşe']);
  });

  test('alınmış ad hata verir', () async {
    final taken = FakeConnection(takenNames: {'ali'});
    final c = ChatController(connection: taken);
    await c.connect(host: '127.0.0.1', username: 'ali');
    await settle();
    expect(c.lastError, ErrorCode.nameTaken);
    expect(c.isConnected, isFalse);
    c.dispose();
  });
}
