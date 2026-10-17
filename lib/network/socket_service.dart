import 'dart:io';
import 'dart:convert';
import 'socket_service.dart';


class SocketService {
  ServerSocket? _server;
  Socket? _client;

  // Sunucu olarak bağlantı bekler.
  Future<void> startServer({
    required int port,
    required void Function(String message) onMessage,
  }) async {
    _server = await ServerSocket.bind(
      InternetAddress.anyIPv4,
      port,
    );

    print('Sunucu başlatıldı: ${_server!.address.address}:$port');

    _server!.listen((Socket client) {
      print('Bir cihaz bağlandı: ${client.remoteAddress.address}');

      _client = client;

      // Karşı taraftan gelen mesajları dinle.
      client.transform(utf8.decoder)
        .transform(const LineSplitter()) //  buraya tekrar bak 
        .listen((String data) {
        final message = (data);

        print('Mesaj alındı: $message');

        onMessage(message);
      });
    });
  }

  // Başka bir cihazdaki sunucuya bağlanır.
  Future<void> connect({
    required String ipAddress,
    required int port,
    required void Function(String message) onMessage,
  }) async {
    _client = await Socket.connect(
      ipAddress,
      port,
    );

    print('Sunucuya bağlanıldı: $ipAddress:$port');

    // Sunucudan gelen mesajları dinle.
    _client!.listen((data) {
      final message = utf8.decode(data);

      print('Mesaj alındı: $message');

      onMessage(message);
    });
  }

  // Mesaj gönderir.
  void sendMessage(String message) {
    if (_client == null) {
      throw StateError('Bağlantı kurulmadan mesaj gönderilemez.');
    }

    _client!.write(message);

    print('Mesaj gönderildi: $message');
  }

  // Bağlantıyı kapatır.
  Future<void> close() async {
    await _client?.close();
    await _server?.close();

    _client = null;
    _server = null;

    print('Bağlantı kapatıldı.');
  }
}