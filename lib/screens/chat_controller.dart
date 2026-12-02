import 'dart:async';

import 'package:flutter/foundation.dart';

import '../crypto/playfair_cipher.dart';
import '../crypto/playfair_key_generator.dart';
import '../protocol/chat_connection.dart';
import '../protocol/message.dart';

/// Herkesin kullandığı ortak Playfair parolası (oda ve özel mesajlar).
const String kSharedPassphrase = 'TRAKYA';

/// Ekranda gösterilen tek bir mesaj.
class ChatEntry {
  ChatEntry({
    required this.from,
    required this.mine,
    required this.encrypted,
    required this.ts,
    this.plain,
    this.error,
  });

  final String from;
  final bool mine;
  final String encrypted;
  final DateTime ts;

  /// Çözülmüş metin. Çözülemediyse `null`.
  final String? plain;

  /// Çözme hatası.
  final String? error;
}

/// Sohbetin tüm durumunu tutar: çevrimiçi listesi, oda ve özel mesajlar, hatalar.
/// Ekranlar yalnızca bu sınıfı dinler ve çağırır; ağ ve şifreleme ayrıntılarını bilmez.
///
/// Oda ve özel mesajlar aynı Playfair anahtarıyla ([kSharedPassphrase]) şifrelenir.
/// Bağlantı [ChatConnection] arayüzü üzerinden kurulur: geliştirirken
/// FakeConnection, gerçek uygulamada ChatClient (lib/network/ws_client.dart) verilir.
class ChatController extends ChangeNotifier {
  ChatController({
    required this.connection,
    String passphrase = kSharedPassphrase,
  }) : _cipher = PlayfairCipher(playfairKeyFromPassphrase(passphrase)) {
    _messageSub = connection.messages.listen(_onMessage);
    _connectionSub = connection.connectionChanges.listen((connected) {
      _connected = connected;
      notifyListeners();
    });
  }

  final ChatConnection connection;
  final PlayfairCipher _cipher;

  late final StreamSubscription<ChatMessage> _messageSub;
  late final StreamSubscription<bool> _connectionSub;

  bool _connected = false;
  List<String> _users = const [];
  final List<ChatEntry> _room = [];
  final Map<String, List<ChatEntry>> _dms = {};
  final Map<String, int> _unread = {};
  int _roomUnread = 0;
  String? _lastError;

  bool get isConnected => _connected;
  String? get me => connection.username;

  /// Çevrimiçi kullanıcılar (kendim hariç).
  List<String> get users =>
      _users.where((u) => u != me).toList(growable: false);

  List<ChatEntry> get roomEntries => List.unmodifiable(_room);
  List<ChatEntry> dmEntries(String peer) =>
      List.unmodifiable(_dms[peer] ?? const []);
  int unreadCount(String peer) => _unread[peer] ?? 0;

  /// Oda ekranı kapalıyken biriken okunmamış oda mesajı sayısı.
  int get roomUnread => _roomUnread;

  /// Özel sohbet geçmişi olan kişiler (odadan ayrılmış olsalar bile).
  List<String> get dmPeers => _dms.keys.toList(growable: false);

  /// Sunucudan gelen son hata kodu (bkz. [ErrorCode]). Ekran gösterdikten sonra [clearError] çağırır.
  String? get lastError => _lastError;
  void clearError() {
    _lastError = null;
    notifyListeners();
  }

  Future<void> connect({required String host, required String username}) =>
      connection.connect(host: host, username: username);

  /// Oda mesajı gönderir. Alfabe dışı karakterde [ArgumentError] fırlatır.
  void sendRoom(String text) {
    final encrypted = _cipher.encrypt(text);
    connection.send(ChatMessage.room(from: me ?? '', encryptedBody: encrypted));
    _room.add(_mine(encrypted, text));
    notifyListeners();
  }

  /// [peer] kişisine özel mesaj gönderir. Alfabe dışı karakterde [ArgumentError] fırlatır.
  void sendDm(String peer, String text) {
    final encrypted = _cipher.encrypt(text);
    connection.send(
      ChatMessage.dm(from: me ?? '', to: peer, encryptedBody: encrypted),
    );
    _dms.putIfAbsent(peer, () => []).add(_mine(encrypted, text));
    notifyListeners();
  }

  /// Özel sohbet ekranı açıldığında okunmamış sayısını sıfırlar.
  void markRead(String peer) {
    if (_unread.remove(peer) != null) notifyListeners();
  }

  /// Oda ekranı açıldığında okunmamış oda sayısını sıfırlar.
  void markRoomRead() {
    if (_roomUnread == 0) return;
    _roomUnread = 0;
    notifyListeners();
  }

  void _onMessage(ChatMessage message) {
    switch (message.type) {
      case MessageType.users:
        _users = message.users;
      case MessageType.leave:
        _users = _users.where((u) => u != message.from).toList();
      case MessageType.room:
        _room.add(_incoming(message));
        _roomUnread++;
      case MessageType.dm:
        _dms.putIfAbsent(message.from, () => []).add(_incoming(message));
        _unread[message.from] = unreadCount(message.from) + 1;
      case MessageType.error:
        _lastError = message.body;
      case MessageType.join:
        // Sunucu istemciye join göndermez; yok sayılır.
        break;
    }
    notifyListeners();
  }

  ChatEntry _mine(String encrypted, String text) => ChatEntry(
    from: me ?? '',
    mine: true,
    encrypted: encrypted,
    plain: normalizePlayfairText(text),
    ts: DateTime.now(),
  );

  ChatEntry _incoming(ChatMessage message) {
    String? plain;
    String? error;
    try {
      plain = _cipher.decrypt(message.body);
    } catch (e) {
      error = 'Çözülemedi: $e';
    }
    return ChatEntry(
      from: message.from,
      mine: false,
      encrypted: message.body,
      ts: message.ts,
      plain: plain,
      error: error,
    );
  }

  @override
  void dispose() {
    _messageSub.cancel();
    _connectionSub.cancel();
    connection.close();
    super.dispose();
  }
}
