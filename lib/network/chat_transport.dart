/// Sohbet bağlantısının ortak arayüzü. Sunucu ([ChatHost]) ve istemci
/// ([ChatClient]) bu arayüzü uygular; ekran hangisi olduğunu bilmek zorunda değildir.
abstract class ChatTransport {
  bool get isConnected;

  /// Şifreli metni bağlı karşı tarafa gönderir.
  void sendMessage(String message);

  /// Bağlantıyı kapatır.
  Future<void> close();
}
