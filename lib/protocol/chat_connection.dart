import 'message.dart';

/// Ekranların sunucuyla konuştuğu ortak bağlantı arayüzü.
///
/// Sunucu katmanı ile ekranlar arasındaki sözleşmedir; değişiklik iki tarafı da etkiler.
/// - Gerçek uygulaması WebSocket istemcisidir (lib/network/ws_client.dart).
/// - Ekranlar yalnızca bu arayüzü kullanır; geliştirme ve testlerde sahte
///   uygulama (lib/network/fake_connection.dart) verilir.
///
/// Sunucu olan cihaz da sohbete bu arayüzle katılır: sunucuyu başlatır ve
/// kendi kendine `127.0.0.1` üzerinden istemci olarak bağlanır. Böylece
/// ekranlar "sunucu muyum, istemci miyim" bilmek zorunda kalmaz.
abstract class ChatConnection {
  /// Sunucuya bağlanır ve hemen `join` mesajını gönderir.
  ///
  /// Sunucu adı reddederse (`error` + name_taken / invalid_name) bu hata
  /// [messages] akışına gelir ve ardından bağlantı kapanır.
  Future<void> connect({
    required String host,
    required String username,
    int port = kChatPort,
  });

  /// Sunucudan gelen tüm mesajlar (users, leave, room, dm, error).
  /// Yayın (broadcast) akışıdır; birden fazla ekran dinleyebilir.
  Stream<ChatMessage> get messages;

  /// Bağlantı açıldığında `true`, kapandığında `false` yayınlar.
  Stream<bool> get connectionChanges;

  bool get isConnected;

  /// Bağlanırken kullanılan kullanıcı adı (bağlanmadan önce `null`).
  String? get username;

  /// Mesajı sunucuya gönderir. Bağlı değilse [StateError] fırlatır.
  /// Gönderilen oda/özel mesaj gönderene geri GELMEZ; ekran kendi mesajını
  /// listeye kendisi ekler.
  void send(ChatMessage message);

  Future<void> close();
}
