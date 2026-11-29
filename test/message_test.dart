import 'package:flutter_application_1/protocol/message.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('encode / decode gidiş-dönüş', () {
    final ts = DateTime.fromMillisecondsSinceEpoch(1700000000000);
    final samples = <ChatMessage>[
      ChatMessage(type: MessageType.join, from: 'ali', ts: ts),
      ChatMessage(type: MessageType.room, from: 'ali', body: 'ŞİFRELİ', ts: ts),
      ChatMessage(
        type: MessageType.dm,
        from: 'ali',
        to: 'ayşe',
        body: 'ŞİFRELİ',
        ts: ts,
      ),
      ChatMessage(
        type: MessageType.users,
        from: ChatMessage.serverName,
        users: ['ali', 'ayşe'],
        ts: ts,
      ),
      ChatMessage(type: MessageType.leave, from: 'ali', ts: ts),
      ChatMessage(
        type: MessageType.error,
        from: ChatMessage.serverName,
        body: ErrorCode.nameTaken,
        ts: ts,
      ),
    ];

    for (final m in samples) {
      test(m.type.name, () {
        final back = ChatMessage.decode(m.encode());
        expect(back.type, m.type);
        expect(back.from, m.from);
        expect(back.to, m.to);
        expect(back.body, m.body);
        expect(back.ts, m.ts);
        expect(back.users, m.users);
      });
    }
  });

  group('hatalı girdiler FormatException verir', () {
    final bad = <String>[
      'merhaba', // JSON değil
      '[1,2]', // nesne değil
      '{"from":"ali"}', // tür yok
      '{"type":"uçmak","from":"ali"}', // bilinmeyen tür
      '{"type":"room","body":"X"}', // from yok
      '{"type":"room","from":"ali"}', // body yok
      '{"type":"dm","from":"ali","body":"X"}', // to yok
      '{"type":"users","from":"#sunucu","users":[1]}', // liste metin değil
    ];
    for (final data in bad) {
      test(data, () {
        expect(() => ChatMessage.decode(data), throwsFormatException);
      });
    }
  });

  test('kullanıcı adı kuralları', () {
    expect(validateUsername('ali'), isNull);
    expect(validateUsername(''), ErrorCode.invalidName);
    expect(validateUsername(' ali'), ErrorCode.invalidName);
    expect(validateUsername('#sunucu'), ErrorCode.invalidName);
    expect(
      validateUsername('a' * (kMaxUsernameLength + 1)),
      ErrorCode.invalidName,
    );
  });
}
