import 'package:flutter_application_1/chat/chat_controller.dart';
import 'package:flutter_application_1/crypto/playfair_cipher.dart';
import 'package:flutter_application_1/crypto/playfair_key_generator.dart';
import 'package:flutter_application_1/network/fake_connection.dart';
import 'package:flutter_application_1/protocol/message.dart';
import 'package:flutter_test/flutter_test.dart';

// Sahte bağlantının yayınladığı mesajların işlenmesini bekler.
Future<void> settle() => Future<void>.delayed(Duration.zero);

void main() {
  late FakeConnection fake;
  late ChatController chat;

  setUp(() async {
    fake = FakeConnection(fakeUsers: ['ayşe', 'mehmet']);
    chat = ChatController(connection: fake, roomPassphrase: 'TRAKYA');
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
    expect(sent.body, isNot('MERHABA ODA'));
    expect(chat.roomEntries.single.plain, 'MERHABA ODA');
  });

  test('gelen oda mesajı oda parolasıyla çözülür', () async {
    final cipher = PlayfairCipher(playfairKeyFromPassphrase('TRAKYA'));
    fake.simulateIncoming(
      ChatMessage.room(from: 'ayşe', encryptedBody: cipher.encrypt('SELAM')),
    );
    await settle();
    expect(chat.roomEntries.single.from, 'ayşe');
    expect(chat.roomEntries.single.plain, 'SELAM');
  });

  test('parola yokken özel mesaj gönderilemez', () {
    expect(() => chat.sendDm('ayşe', 'SELAM'), throwsStateError);
  });

  test('özel mesaj gider, yankı geri gelip çözülür', () async {
    chat.setDmPassphrase('ayşe', 'GİZLİ');
    chat.sendDm('ayşe', 'Nasılsın?');
    await settle();

    expect(fake.sent.single.to, 'ayşe');
    final entries = chat.dmEntries('ayşe');
    expect(entries.length, 2);
    expect(entries.last.mine, isFalse);
    expect(entries.last.plain, 'NASILSIN?');
    expect(chat.unreadCount('ayşe'), 1);
    chat.markRead('ayşe');
    expect(chat.unreadCount('ayşe'), 0);
  });

  test('parolasız gelen özel mesaj, parola girilince çözülür', () async {
    final cipher = PlayfairCipher(playfairKeyFromPassphrase('GİZLİ'));
    fake.simulateIncoming(
      ChatMessage.dm(
        from: 'mehmet',
        to: 'ali',
        encryptedBody: cipher.encrypt('SELAM'),
      ),
    );
    await settle();
    expect(chat.dmEntries('mehmet').single.plain, isNull);

    chat.setDmPassphrase('mehmet', 'GİZLİ');
    expect(chat.dmEntries('mehmet').single.plain, 'SELAM');
  });

  test('ayrılan kullanıcı listeden çıkar', () async {
    fake.simulateLeave('mehmet');
    await settle();
    expect(chat.users, ['ayşe']);
  });

  test('alınmış ad hata verir', () async {
    final taken = FakeConnection(takenNames: {'ali'});
    final c = ChatController(connection: taken, roomPassphrase: 'TRAKYA');
    await c.connect(host: '127.0.0.1', username: 'ali');
    await settle();
    expect(c.lastError, ErrorCode.nameTaken);
    expect(c.isConnected, isFalse);
    c.dispose();
  });
}
