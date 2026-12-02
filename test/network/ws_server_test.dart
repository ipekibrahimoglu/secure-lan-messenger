import 'dart:async';
import 'dart:io';

import 'package:flutter_application_1/network/ws_client.dart';
import 'package:flutter_application_1/network/ws_server.dart';
import 'package:flutter_application_1/protocol/message.dart';
import 'package:flutter_test/flutter_test.dart';

const _timeout = Duration(seconds: 3);

/// Testte sohbete katılan bir kullanıcı: gelen her mesajı [received] listesine yazar.
class _User {
  _User(this.name) {
    connection.messages.listen(received.add);
  }

  final String name;
  final WsChatConnection connection = WsChatConnection();
  final List<ChatMessage> received = [];

  /// [test]'e uyan mesajı bekler. [after] verilirse yalnızca listenin o
  /// sırasından sonra gelen mesajlara bakar (eski mesajlar karışmasın).
  Future<ChatMessage> waitFor(
    bool Function(ChatMessage m) test, {
    int after = 0,
  }) {
    final already = received.skip(after).where(test).firstOrNull;
    if (already != null) return Future.value(already);
    return connection.messages.firstWhere(test).timeout(_timeout);
  }
}

void main() {
  late ChatServer server;
  final users = <_User>[];

  Future<_User> join(String name) async {
    final user = _User(name);
    users.add(user);
    final joined = user.connection.messages
        .firstWhere((m) => m.type == MessageType.users && m.users.contains(name))
        .timeout(_timeout);
    await user.connection.connect(
      host: '127.0.0.1',
      username: name,
      port: server.boundPort!,
    );
    await joined;
    return user;
  }

  setUp(() async {
    server = ChatServer();
    await server.start(port: 0, address: InternetAddress.loopbackIPv4);
  });

  tearDown(() async {
    for (final user in users) {
      await user.connection.close();
    }
    users.clear();
    await server.close();
  });

  test('üç kişi katılır ve herkes güncel listeyi alır', () async {
    final ali = await join('ali');
    await join('ayse');
    await join('mehmet');

    final list = await ali.waitFor(
      (m) => m.type == MessageType.users && m.users.length == 3,
    );
    expect(list.users, ['ali', 'ayse', 'mehmet']);
    expect(server.onlineUsers, ['ali', 'ayse', 'mehmet']);
  });

  test('oda mesajını gönderen hariç herkes alır, from kayıtlı ad olur', () async {
    final ali = await join('ali');
    final ayse = await join('ayse');
    final mehmet = await join('mehmet');

    // Başkası adına göndermeyi dener; sunucu from alanını düzeltmeli.
    ali.connection.send(
      ChatMessage.room(from: 'sahte', encryptedBody: 'SIFRELI'),
    );

    final toAyse = await ayse.waitFor((m) => m.type == MessageType.room);
    final toMehmet = await mehmet.waitFor((m) => m.type == MessageType.room);
    expect(toAyse.from, 'ali');
    expect(toAyse.body, 'SIFRELI');
    expect(toMehmet.from, 'ali');

    // Gönderenin kendi mesajı geri gelmemeli: ayse'nin bir sonraki oda
    // mesajı ali'ye ulaştığında, ali'nin elinde yalnızca o olmalı.
    ayse.connection.send(ChatMessage.room(from: 'ayse', encryptedBody: 'X'));
    await ali.waitFor((m) => m.type == MessageType.room);
    final roomsForAli = ali.received.where((m) => m.type == MessageType.room);
    expect(roomsForAli.map((m) => m.from), ['ayse']);
  });

  test('özel mesajı yalnızca alıcı alır', () async {
    final ali = await join('ali');
    final ayse = await join('ayse');
    final mehmet = await join('mehmet');

    ayse.connection.send(
      ChatMessage.dm(from: 'ayse', to: 'mehmet', encryptedBody: 'GIZLI'),
    );
    final dm = await mehmet.waitFor((m) => m.type == MessageType.dm);
    expect(dm.from, 'ayse');
    expect(dm.to, 'mehmet');
    expect(dm.body, 'GIZLI');

    // Sunucu mesajları sırayla işler: ali bu oda mesajını aldığında,
    // özel mesaj ona gitseydi ondan önce gelmiş olurdu.
    ayse.connection.send(ChatMessage.room(from: 'ayse', encryptedBody: 'X'));
    await ali.waitFor((m) => m.type == MessageType.room);
    expect(ali.received.where((m) => m.type == MessageType.dm), isEmpty);
    expect(ayse.received.where((m) => m.type == MessageType.dm), isEmpty);
  });

  test('olmayan kişiye özel mesaj unknown_recipient döner', () async {
    final ali = await join('ali');

    ali.connection.send(
      ChatMessage.dm(from: 'ali', to: 'yok', encryptedBody: 'X'),
    );
    final error = await ali.waitFor((m) => m.type == MessageType.error);
    expect(error.body, ErrorCode.unknownRecipient);
    expect(ali.connection.isConnected, isTrue);
  });

  test('aynı ad reddedilir ve bağlantı kapanır', () async {
    await join('ali');

    final copy = _User('ali');
    users.add(copy);
    final closed = copy.connection.connectionChanges
        .firstWhere((connected) => !connected)
        .timeout(_timeout);
    await copy.connection.connect(
      host: '127.0.0.1',
      username: 'ali',
      port: server.boundPort!,
    );

    final error = await copy.waitFor((m) => m.type == MessageType.error);
    expect(error.body, ErrorCode.nameTaken);
    await closed;
    expect(server.onlineUsers, ['ali']);
  });

  test('geçersiz ad reddedilir', () async {
    final user = _User('#sunucu');
    users.add(user);
    await user.connection.connect(
      host: '127.0.0.1',
      username: '#sunucu',
      port: server.boundPort!,
    );
    final error = await user.waitFor((m) => m.type == MessageType.error);
    expect(error.body, ErrorCode.invalidName);
  });

  test('ilk mesaj join değilse not_joined gönderilip bağlantı kapanır', () async {
    final socket = await WebSocket.connect(
      'ws://127.0.0.1:${server.boundPort}$kChatPath',
    );
    final replies = <String>[];
    final done = Completer<void>();
    socket.listen(
      (dynamic data) => replies.add(data as String),
      onDone: done.complete,
    );

    socket.add(ChatMessage.room(from: 'ali', encryptedBody: 'X').encode());
    await done.future.timeout(_timeout);

    expect(replies, hasLength(1));
    final error = ChatMessage.decode(replies.single);
    expect(error.type, MessageType.error);
    expect(error.body, ErrorCode.notJoined);
  });

  test('biri ayrılınca herkese leave ve güncel users gider', () async {
    final ali = await join('ali');
    final ayse = await join('ayse');
    final mehmet = await join('mehmet');

    // Ayrılmadan önce gelen eski listeleri saymamak için yeri işaretle.
    final mark = ali.received.length;
    await mehmet.connection.close();

    final leaveForAli = await ali.waitFor((m) => m.type == MessageType.leave);
    final leaveForAyse = await ayse.waitFor((m) => m.type == MessageType.leave);
    expect(leaveForAli.from, 'mehmet');
    expect(leaveForAyse.from, 'mehmet');

    final list = await ali.waitFor(
      (m) => m.type == MessageType.users,
      after: mark,
    );
    expect(list.users, ['ali', 'ayse']);
    expect(server.onlineUsers, ['ali', 'ayse']);
  });
}
