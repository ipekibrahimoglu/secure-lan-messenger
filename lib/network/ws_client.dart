import 'dart:async';

import 'package:web_socket_channel/web_socket_channel.dart';

import '../protocol/chat_connection.dart';
import '../protocol/message.dart';

/// [ChatConnection] arayüzünün gerçek WebSocket uygulaması.
///
/// dart:io gerektirmez; masaüstünde, mobilde ve tarayıcıda çalışır.
class WsChatConnection implements ChatConnection {
  final StreamController<ChatMessage> _messages =
      StreamController<ChatMessage>.broadcast();
  final StreamController<bool> _connectionChanges =
      StreamController<bool>.broadcast();

  WebSocketChannel? _channel;
  StreamSubscription<dynamic>? _subscription;
  bool _connected = false;
  String? _username;

  @override
  Stream<ChatMessage> get messages => _messages.stream;

  @override
  Stream<bool> get connectionChanges => _connectionChanges.stream;

  @override
  bool get isConnected => _connected;

  @override
  String? get username => _username;

  @override
  Future<void> connect({
    required String host,
    required String username,
    int port = kChatPort,
  }) async {
    if (_channel != null) {
      throw StateError('Bağlantı zaten açık.');
    }

    final uri = Uri(scheme: 'ws', host: host, port: port, path: kChatPath);
    final channel = WebSocketChannel.connect(uri);
    // Sunucuya ulaşılamazsa hata buradan fırlar.
    await channel.ready;

    _channel = channel;
    _username = username;
    _connected = true;
    _connectionChanges.add(true);

    _subscription = channel.stream.listen(
      (dynamic data) {
        if (data is! String) return;
        try {
          _messages.add(ChatMessage.decode(data));
        } on FormatException {
          // Okunamayan mesajı yok say.
        }
      },
      onDone: _handleClosed,
      onError: (Object error) => _handleClosed(),
      cancelOnError: true,
    );

    channel.sink.add(ChatMessage.join(username).encode());
  }

  void _handleClosed() {
    _channel = null;
    _subscription = null;
    if (!_connected) return;

    _connected = false;
    _connectionChanges.add(false);
  }

  @override
  void send(ChatMessage message) {
    final channel = _channel;
    if (channel == null || !_connected) {
      throw StateError('Bağlantı kurulmadan mesaj gönderilemez.');
    }
    channel.sink.add(message.encode());
  }

  @override
  Future<void> close() async {
    final channel = _channel;
    final subscription = _subscription;
    _handleClosed();
    await subscription?.cancel();
    await channel?.sink.close();
  }
}
