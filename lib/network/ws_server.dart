import 'dart:io';

import '../protocol/message.dart';

/// Çok kullanıcılı WebSocket sohbet sunucusu.
///
/// - [kChatPath] yolunda gelen istemcileri kabul eder. İstemcinin İLK mesajı
///   `join` olmalıdır; ad geçersizse ya da alınmışsa `error` gönderilip
///   bağlantı kapatılır.
/// - `room` mesajını gönderen hariç herkese, `dm` mesajını yalnızca `to`
///   kişisine iletir. Gelen mesajın `from` alanı kayıtlı adla değiştirilir.
/// - Biri katılınca herkese `users`, ayrılınca `leave` ve `users` gönderir.
/// - [webRoot] verilirse o klasördeki web derlemesini HTTP ile sunar.
///
/// Sunucu olan cihaz sohbete katılmak için kendi kendine `127.0.0.1`
/// üzerinden istemci olarak bağlanır (bkz. ChatConnection).
///
/// Yalnızca dart:io olan ortamlarda derlenir; web için ws_server_stub.dart kullanılır.
class ChatServer {
  ChatServer({this.onLog});

  /// Sunucu olaylarını (bağlandı, ayrıldı, reddedildi) bildirmek için.
  final void Function(String line)? onLog;

  HttpServer? _server;
  bool _closing = false;

  /// Kullanıcı adı -> bağlantı. Katılma sırası korunur.
  final Map<String, WebSocket> _users = {};

  /// Bağlanmış ama henüz `join` göndermemiş soketler.
  final Set<WebSocket> _pending = {};

  /// Sunucunun gerçekten dinlediği port. `port: 0` ile başlatılan testlerde
  /// işletim sisteminin seçtiği portu öğrenmek için kullanılır.
  int? get boundPort => _server?.port;

  bool get isRunning => _server != null;

  /// Şu an çevrimiçi olan kullanıcılar (katılma sırasıyla).
  List<String> get onlineUsers => List.unmodifiable(_users.keys);

  /// Sunucuyu başlatır. [address] verilmezse tüm ağ arayüzlerinde dinler.
  Future<void> start({
    int port = kChatPort,
    String? webRoot,
    InternetAddress? address,
  }) async {
    if (_server != null) {
      throw StateError('Sunucu zaten çalışıyor.');
    }

    _closing = false;
    final server = await HttpServer.bind(
      address ?? InternetAddress.anyIPv4,
      port,
    );
    _server = server;
    _log('Sunucu başlatıldı: ${server.address.address}:${server.port}');

    server.listen((HttpRequest request) async {
      try {
        await _handleRequest(request, webRoot);
      } catch (error) {
        _log('İstek işlenemedi: $error');
      }
    });
  }

  Future<void> _handleRequest(HttpRequest request, String? webRoot) async {
    if (request.uri.path == kChatPath) {
      if (!WebSocketTransformer.isUpgradeRequest(request)) {
        request.response.statusCode = HttpStatus.badRequest;
        await request.response.close();
        return;
      }
      final socket = await WebSocketTransformer.upgrade(request);
      _accept(socket, request.connectionInfo?.remoteAddress.address);
      return;
    }

    if (webRoot != null) {
      await _serveFile(request, webRoot);
      return;
    }

    request.response.statusCode = HttpStatus.notFound;
    await request.response.close();
  }

  void _accept(WebSocket socket, String? remoteAddress) {
    if (_closing) {
      socket.close();
      return;
    }

    _pending.add(socket);
    _log('Yeni bağlantı: ${remoteAddress ?? '?'}');

    // Bu bağlantıya kayıtlı kullanıcı adı; join kabul edilene kadar null.
    String? name;

    socket.listen(
      (dynamic data) {
        if (data is! String) {
          _handleBadMessage(socket, joined: name != null);
          return;
        }

        final ChatMessage message;
        try {
          message = ChatMessage.decode(data);
        } on FormatException {
          _handleBadMessage(socket, joined: name != null);
          return;
        }

        final current = name;
        if (current == null) {
          name = _handleJoin(socket, message);
        } else {
          _route(current, socket, message);
        }
      },
      onDone: () => _drop(socket, name),
      onError: (Object error) {
        _log('Bağlantı hatası: $error');
        _drop(socket, name);
      },
      cancelOnError: true,
    );
  }

  /// İlk mesajı işler. Kabul edilirse kayıtlı adı, edilmezse null döner.
  String? _handleJoin(WebSocket socket, ChatMessage message) {
    if (message.type != MessageType.join) {
      _reject(socket, ErrorCode.notJoined);
      return null;
    }

    final name = message.from;
    final invalid = validateUsername(name);
    if (invalid != null) {
      _reject(socket, invalid);
      return null;
    }
    if (_users.containsKey(name)) {
      _reject(socket, ErrorCode.nameTaken);
      return null;
    }

    _pending.remove(socket);
    _users[name] = socket;
    _log('Katıldı: $name (${_users.length} kişi)');
    _broadcast(ChatMessage.userList(onlineUsers));
    return name;
  }

  /// Katılmış bir kullanıcıdan gelen mesajı yönlendirir.
  void _route(String sender, WebSocket socket, ChatMessage message) {
    // Başkası adına mesaj gönderilemesin: from her zaman kayıtlı ad.
    final outgoing = message.copyWith(from: sender);

    switch (message.type) {
      case MessageType.room:
        _broadcast(outgoing, except: socket);
      case MessageType.dm:
        final recipient = _users[message.to];
        if (recipient == null) {
          _send(
            socket,
            ChatMessage.error(ErrorCode.unknownRecipient, to: sender),
          );
        } else {
          _send(recipient, outgoing);
        }
      case MessageType.join:
      case MessageType.leave:
      case MessageType.users:
      case MessageType.error:
        // Bu türleri yalnızca sunucu gönderir (join de yalnızca bir kez).
        _send(socket, ChatMessage.error(ErrorCode.badMessage, to: sender));
    }
  }

  void _handleBadMessage(WebSocket socket, {required bool joined}) {
    if (joined) {
      // Katılmış kullanıcıyı tek bozuk mesaj yüzünden atmıyoruz.
      _send(socket, ChatMessage.error(ErrorCode.badMessage));
    } else {
      _reject(socket, ErrorCode.badMessage);
    }
  }

  /// Hata gönderir ve bağlantıyı kapatır (join aşamasındaki hatalar için).
  void _reject(WebSocket socket, String code) {
    _log('Bağlantı reddedildi: $code');
    _pending.remove(socket);
    _send(socket, ChatMessage.error(code));
    socket.close(WebSocketStatus.policyViolation, code);
  }

  /// Bağlantı kapandığında temizlik yapar ve diğerlerine haber verir.
  void _drop(WebSocket socket, String? name) {
    _pending.remove(socket);
    socket.close();

    if (name == null || !identical(_users[name], socket)) return;

    _users.remove(name);
    _log('Ayrıldı: $name (${_users.length} kişi)');
    if (_closing) return;

    _broadcast(ChatMessage.leave(name));
    _broadcast(ChatMessage.userList(onlineUsers));
  }

  void _broadcast(ChatMessage message, {WebSocket? except}) {
    final encoded = message.encode();
    for (final socket in List<WebSocket>.of(_users.values)) {
      if (!identical(socket, except)) _sendRaw(socket, encoded);
    }
  }

  void _send(WebSocket socket, ChatMessage message) =>
      _sendRaw(socket, message.encode());

  void _sendRaw(WebSocket socket, String data) {
    try {
      socket.add(data);
    } catch (_) {
      // Soket bu arada kapanmış olabilir; onDone temizliği yapacak.
    }
  }

  void _log(String line) => onLog?.call(line);

  // Web derlemesindeki dosyaları (html, js, css vb.) HTTP ile sunar.
  Future<void> _serveFile(HttpRequest request, String webRoot) async {
    final relative = request.uri.path == '/'
        ? 'index.html'
        : request.uri.path.substring(1);
    final file = File('$webRoot/$relative');

    // Klasör dışına çıkan yolları (..) reddet.
    if (relative.contains('..') || !await file.exists()) {
      request.response.statusCode = HttpStatus.notFound;
      // Web derlemesi hiç yoksa boş 404 yerine ne yapılacağını söyle.
      if (!await Directory(webRoot).exists()) {
        request.response.headers.contentType = ContentType.text;
        request.response.write(
          'Web arayüzü bulunamadı ($webRoot). Sunucu olan cihazda proje '
          'klasöründe önce "flutter build web" komutunu çalıştırın.',
        );
      }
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

  /// Tüm bağlantıları ve sunucuyu kapatır.
  Future<void> close() async {
    _closing = true;
    final sockets = [..._users.values, ..._pending];
    _users.clear();
    _pending.clear();
    for (final socket in sockets) {
      await socket.close(WebSocketStatus.goingAway);
    }

    await _server?.close(force: true);
    _server = null;
    _log('Sunucu kapatıldı.');
  }
}

/// Bu cihazın yerel ağdaki IPv4 adresleri (127.0.0.1 hariç). Sunucu olan
/// cihaz, diğerlerinin bağlanacağı adresi ekranda göstermek için kullanır.
Future<List<String>> localIpAddresses() async {
  try {
    final interfaces = await NetworkInterface.list(
      type: InternetAddressType.IPv4,
      includeLoopback: false,
    );
    return [
      for (final interface in interfaces)
        for (final address in interface.addresses) address.address,
    ];
  } catch (_) {
    return const [];
  }
}
