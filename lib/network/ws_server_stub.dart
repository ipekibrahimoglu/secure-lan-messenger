import 'chat_transport.dart';

/// Web derlemesi için yer tutucu. Tarayıcı sunucu olamaz; bu sınıf yalnızca
/// derlemenin hata vermemesi için vardır ve kullanılırsa açık bir hata verir.
class ChatHost implements ChatTransport {
  ChatHost({void Function(int connectionCount)? onConnectionChanged});

  @override
  bool get isConnected => false;

  Future<void> start({
    required int port,
    required void Function(String message) onMessage,
    String? webRoot,
  }) {
    throw UnsupportedError('Tarayıcıdan sunucu başlatılamaz.');
  }

  @override
  void sendMessage(String message) {
    throw UnsupportedError('Tarayıcıdan sunucu başlatılamaz.');
  }

  @override
  Future<void> close() async {}
}
