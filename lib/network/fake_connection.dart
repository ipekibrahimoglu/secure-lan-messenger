import 'dart:async';

import '../protocol/chat_connection.dart';
import '../protocol/message.dart';

/// Gerçek sunucu olmadan ekranları denemek için sahte bağlantı.
///
/// - [connect] kullanıcı adını [validateUsername] ile kontrol eder; [takenNames]
///   içindeyse `name_taken` hatası verip kapanır.
/// - Kabul edilirse kendisi ve [fakeUsers] ile bir `users` listesi yayınlar.
/// - [echoDm] açıksa, sahte bir kullanıcıya gönderilen özel mesaj aynı şifreli
///   metinle geri gelir (herkes aynı anahtarı kullandığı için çözülebilir).
/// - Testler [sent] listesine bakarak ne gönderildiğini kontrol edebilir ve
///   [simulateIncoming], [simulateJoin], [simulateLeave] ile sunucu davranışını taklit eder.
class FakeConnection implements ChatConnection {
  FakeConnection({
    List<String> fakeUsers = const ['ayşe', 'mehmet'],
    this.takenNames = const {},
    this.echoDm = true,
  }) : _others = List.of(fakeUsers);

  final Set<String> takenNames;
  final bool echoDm;

  final List<String> _others;
  final List<ChatMessage> sent = [];

  final _messages = StreamController<ChatMessage>.broadcast();
  final _connection = StreamController<bool>.broadcast();

  bool _connected = false;
  String? _username;

  @override
  Stream<ChatMessage> get messages => _messages.stream;

  @override
  Stream<bool> get connectionChanges => _connection.stream;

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
    // Gerçek ağ gecikmesini taklit et.
    await Future<void>.delayed(Duration.zero);

    _connected = true;
    _username = username;
    _connection.add(true);

    final error =
        validateUsername(username) ??
        (takenNames.contains(username) || _others.contains(username)
            ? ErrorCode.nameTaken
            : null);
    if (error != null) {
      _emit(ChatMessage.error(error, to: username));
      await close();
      return;
    }

    _emitUsers();
  }

  @override
  void send(ChatMessage message) {
    if (!_connected) {
      throw StateError('Bağlantı kurulmadan mesaj gönderilemez.');
    }

    // Sunucu gibi davran: `from` alanını kayıtlı adla değiştir.
    final stamped = message.copyWith(from: _username);
    sent.add(stamped);

    if (stamped.type == MessageType.dm) {
      final to = stamped.to!;
      if (!_others.contains(to)) {
        _emit(ChatMessage.error(ErrorCode.unknownRecipient, to: _username));
      } else if (echoDm) {
        _emit(
          ChatMessage.dm(from: to, to: _username!, encryptedBody: stamped.body),
        );
      }
    }
  }

  /// Sunucudan bir mesaj gelmiş gibi yapar.
  void simulateIncoming(ChatMessage message) => _emit(message);

  /// Yeni bir kullanıcı katılmış gibi yapar.
  void simulateJoin(String name) {
    if (_others.contains(name)) return;
    _others.add(name);
    _emitUsers();
  }

  /// Bir kullanıcı ayrılmış gibi yapar.
  void simulateLeave(String name) {
    if (!_others.remove(name)) return;
    _emit(ChatMessage.leave(name));
    _emitUsers();
  }

  /// Sunucu bağlantıyı koparmış gibi yapar.
  Future<void> simulateDisconnect() => close();

  void _emitUsers() {
    final name = _username;
    _emit(ChatMessage.userList([if (name != null) name, ..._others]));
  }

  void _emit(ChatMessage message) {
    if (!_messages.isClosed) _messages.add(message);
  }

  @override
  Future<void> close() async {
    if (!_connected) return;
    _connected = false;
    _connection.add(false);
  }
}
