import 'dart:async';

import 'package:web_socket_channel/web_socket_channel.dart';

import 'chat_transport.dart';

/// WebSocket istemcisi. Hem masaüstünde hem tarayıcıda çalışır (dart:io gerektirmez).
class ChatClient implements ChatTransport {
  ChatClient({this.onConnectionChanged});

  /// Bağlantı açıldığında (1) ya da kapandığında (0) çağrılır.
  final void Function(int connectionCount)? onConnectionChanged;

  WebSocketChannel? _channel;
  bool _connected = false;

  @override
  bool get isConnected => _connected;

  /// Sunucudaki /ws adresine bağlanır.
  ///
  /// [timeout] içinde bağlantı kurulamazsa [TimeoutException] fırlatır.
  Future<void> connect({
    required String host,
    required int port,
    required void Function(String message) onMessage,
    Duration timeout = const Duration(seconds: 10),
  }) async {
    final channel = WebSocketChannel.connect(Uri.parse('ws://$host:$port/ws'));
    try {
      await channel.ready.timeout(timeout);
    } catch (_) {
      // Yarım kalan bağlantı denemesini kapat, hatayı ekrana bırak.
      unawaited(channel.sink.close().catchError((_) {}));
      rethrow;
    }

    _channel = channel;
    _connected = true;
    onConnectionChanged?.call(1);

    channel.stream.listen(
      (dynamic data) {
        if (data is String) onMessage(data);
      },
      onDone: _handleClosed,
      onError: (Object error) => _handleClosed(),
      cancelOnError: true,
    );
  }

  void _handleClosed() {
    if (!_connected) return;

    _connected = false;
    onConnectionChanged?.call(0);
  }

  @override
  void sendMessage(String message) {
    final channel = _channel;
    if (channel == null || !_connected) {
      throw StateError('Bağlantı kurulmadan mesaj gönderilemez.');
    }

    channel.sink.add(message);
  }

  @override
  Future<void> close() async {
    _connected = false;
    await _channel?.sink.close();
    _channel = null;
  }
}
