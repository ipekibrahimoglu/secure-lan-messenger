import 'dart:io';

import 'chat_transport.dart';
import 'network_config.dart';

/// WebSocket sunucusu. Hem web arayüzünü dosya olarak sunar hem de
/// /ws yolunda gelen istemcileri kabul edip mesajları aktarır.
///
/// Yalnızca masaüstü (dart:io) ortamında derlenir; web için ws_server_stub.dart kullanılır.
class ChatHost implements ChatTransport {
  ChatHost({this.onConnectionChanged});

  /// Bağlı istemci sayısı değiştiğinde çağrılır.
  final void Function(int connectionCount)? onConnectionChanged;

  HttpServer? _server;
  final List<WebSocket> _clients = [];

  int? get boundPort => _server?.port;

  @override
  bool get isConnected => _clients.isNotEmpty;

  /// Sunucuyu başlatır. [webRoot] verilirse, o klasördeki web derlemesi sunulur.
  Future<void> start({
    required int port,
    required void Function(String message) onMessage,
    String? webRoot,
  }) async {
    _server = await HttpServer.bind(InternetAddress.anyIPv4, port);
    print('Sunucu başlatıldı: ${InternetAddress.anyIPv4.address}:$port');

    _server!.listen((HttpRequest request) async {
      print('Gelen istek: ${request.method} ${request.uri}');
      if (request.uri.path == '/ws' &&
          WebSocketTransformer.isUpgradeRequest(request)) {
        await _acceptClient(request, onMessage);
      } else if (webRoot != null) {
        await _serveFile(request, webRoot);
      } else {
        request.response.statusCode = HttpStatus.notFound;
        await request.response.close();
      }
    });
  }

  Future<void> _acceptClient(
    HttpRequest request,
    void Function(String message) onMessage,
  ) async {
    // Sınır dolduysa bağlantıyı kabul etmeden reddet.
    if (_clients.length >= kMaxClients) {
      print('Bağlantı reddedildi (en fazla $kMaxClients istemci).');
      request.response.statusCode = HttpStatus.serviceUnavailable;
      await request.response.close();
      return;
    }

    final socket = await WebSocketTransformer.upgrade(request);
    _clients.add(socket);
    onConnectionChanged?.call(_clients.length);
    print('İstemci bağlandı: ${request.connectionInfo?.remoteAddress.address}');

    socket.listen(
      (dynamic data) {
        if (data is! String) return;
        onMessage(data);
        _relayFrom(socket, data);
      },
      onDone: () => _remove(socket),
      onError: (Object error) {
        print('Bağlantı hatası: $error');
        _remove(socket);
      },
      cancelOnError: true,
    );
  }

  // Bir istemciden gelen mesajı, gönderen hariç diğer istemcilere iletir.
  void _relayFrom(WebSocket sender, String message) {
    for (final socket in List<WebSocket>.of(_clients)) {
      if (socket != sender) {
        socket.add(message);
      }
    }
  }

  void _remove(WebSocket socket) {
    if (!_clients.remove(socket)) return;

    socket.close();
    onConnectionChanged?.call(_clients.length);
    print('İstemci ayrıldı.');
  }

  // Bağlı tüm istemcilere mesaj gönderir (sunucunun kendi mesajları).
  @override
  void sendMessage(String message) {
    if (_clients.isEmpty) {
      throw StateError('Bağlantı kurulmadan mesaj gönderilemez.');
    }

    for (final socket in List<WebSocket>.of(_clients)) {
      socket.add(message);
    }
  }

  // Web derlemesindeki dosyaları (html, js, css vb.) HTTP ile sunar.
  Future<void> _serveFile(HttpRequest request, String webRoot) async {
    final relative = request.uri.path == '/'
        ? 'index.html'
        : request.uri.path.substring(1);
    final file = File('$webRoot/$relative');

    // Klasör dışına çıkan yolları (..) reddet.
    if (relative.contains('..') || !await file.exists()) {
      request.response.statusCode = HttpStatus.notFound;
      await request.response.close();
      return;
    }

    request.response.headers.contentType = ContentType.parse(
      _mimeType(relative),
    );
    await request.response.addStream(file.openRead());
    await request.response.close();
  }

  String _mimeType(String path) {
    if (path.endsWith('.html')) return 'text/html; charset=utf-8';
    if (path.endsWith('.js')) return 'application/javascript';
    if (path.endsWith('.css')) return 'text/css';
    if (path.endsWith('.json')) return 'application/json';
    if (path.endsWith('.png')) return 'image/png';
    if (path.endsWith('.ico')) return 'image/x-icon';
    if (path.endsWith('.wasm')) return 'application/wasm';
    if (path.endsWith('.ttf')) return 'font/ttf';
    if (path.endsWith('.otf')) return 'font/otf';
    return 'application/octet-stream';
  }

  @override
  Future<void> close() async {
    for (final socket in List<WebSocket>.of(_clients)) {
      await socket.close();
    }
    _clients.clear();

    await _server?.close();
    _server = null;
    print('Sunucu kapatıldı.');
  }
}
