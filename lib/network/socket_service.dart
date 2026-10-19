import 'dart:convert';
import 'dart:io';

/// TCP üzerinden satır tabanlı mesajlaşma sağlar.
///
/// Aynı sınıf hem sunucu ([startServer]) hem istemci ([connect]) olarak
/// kullanılabilir. Her mesaj tek satır olarak gönderilir ve alıcı tarafta
/// satır satır okunur.
class SocketService {
  SocketService({this.onConnectionChanged});

  /// Bir bağlantı açıldığında ya da kapandığında, güncel bağlantı sayısıyla çağrılır.
  final void Function(int connectionCount)? onConnectionChanged;

  ServerSocket? _server;

  // Açık olan tüm bağlantılar (sunucuya gelen istemciler ya da bağlanılan sunucu).
  final List<Socket> _sockets = [];

  bool get isConnected => _sockets.isNotEmpty;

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
      _attach(client, onMessage);
    });
  }

  // Başka bir cihazdaki sunucuya bağlanır.
  Future<void> connect({
    required String ipAddress,
    required int port,
    required void Function(String message) onMessage,
  }) async {
    final socket = await Socket.connect(
      ipAddress,
      port,
      timeout: const Duration(seconds: 5),
    );

    print('Sunucuya bağlanıldı: $ipAddress:$port');
    _attach(socket, onMessage);
  }

  // Soketi listeye ekler ve gelen satırları onMessage'a iletir.
  void _attach(Socket socket, void Function(String message) onMessage) {
    socket.setOption(SocketOption.tcpNoDelay, true);
    _sockets.add(socket);
    onConnectionChanged?.call(_sockets.length);

    socket
        .cast<List<int>>()
        .transform(utf8.decoder)
        .transform(const LineSplitter())
        .listen(
          (String data) {
            print('Mesaj alındı: $data');
            onMessage(data);
          },
          onError: (Object error) {
            print('Bağlantı hatası: $error');
            _remove(socket);
          },
          onDone: () {
            print('Karşı taraf bağlantıyı kapattı.');
            _remove(socket);
          },
          cancelOnError: true,
        );

    // Yazma hatalarını (kopuk bağlantıya yazma gibi) da yakala; yakalanmazsa
    // uygulama hata ile çöker.
    socket.done.then(
      (_) => _remove(socket),
      onError: (Object error) {
        print('Yazma hatası: $error');
        _remove(socket);
      },
    );
  }

  void _remove(Socket socket) {
    // Aynı soket hem onDone hem de done üzerinden gelebilir; ikinci çağrıyı yok say.
    if (!_sockets.remove(socket)) return;

    socket.destroy();
    onConnectionChanged?.call(_sockets.length);
  }

  // Bağlı tüm karşı taraflara mesaj gönderir.
  void sendMessage(String message) {
    if (_sockets.isEmpty) {
      throw StateError('Bağlantı kurulmadan mesaj gönderilemez.');
    }

    // writeln() sonuna otomatik olarak \n ekler (LineSplitter için şarttır).
    for (final socket in List<Socket>.of(_sockets)) {
      socket.writeln(message);
    }

    print('Mesaj gönderildi: $message');
  }

  // Tüm bağlantıları ve sunucuyu kapatır.
  Future<void> close() async {
    for (final socket in List<Socket>.of(_sockets)) {
      await socket.close();
    }
    _sockets.clear();

    await _server?.close();
    _server = null;

    print('Bağlantı kapatıldı.');
  }
}
