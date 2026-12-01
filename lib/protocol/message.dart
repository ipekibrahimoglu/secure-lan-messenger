import 'dart:convert';

/// Sunucu ve istemcinin birlikte kullandığı mesaj biçimi (protokol).
///
/// Sunucu ve ekranlar bu biçime göre yazılır; bir alanı değiştirmek iki tarafı da
/// etkiler. Kurallar docs/PROTOKOL.md dosyasında özetlenir.
///
/// Her WebSocket metin çerçevesi tek bir JSON nesnesidir:
/// `{"type": "...", "from": "...", "to": "...", "body": "...", "ts": 0, "users": [...]}`

/// Sunucunun dinlediği port ve WebSocket yolu.
const int kChatPort = 5050;
const String kChatPath = '/ws';

/// Kullanıcı adı için en fazla karakter sayısı.
const int kMaxUsernameLength = 20;

/// Mesaj türleri.
enum MessageType {
  /// İstemci -> sunucu. Bağlandıktan sonra gönderilen İLK mesaj. `from` = kullanıcı adı.
  join,

  /// Sunucu -> herkes. Bir kullanıcı ayrıldığında. `from` = ayrılan kullanıcı.
  leave,

  /// Sunucu -> herkes. Çevrimiçi kullanıcı listesi; her katılma/ayrılmada yeniden gönderilir.
  users,

  /// İstemci -> sunucu -> diğer herkes. Oda mesajı; `body` ortak Playfair anahtarıyla (TRAKYA) şifrelidir.
  room,

  /// İstemci -> sunucu -> yalnızca `to`. Özel mesaj; `body` aynı ortak anahtarla şifrelidir.
  dm,

  /// Sunucu -> tek istemci. Hata bildirimi; `body` hata kodudur (bkz. [ErrorCode]).
  error,
}

/// `error` mesajlarının `body` alanında gönderilen kodlar.
abstract final class ErrorCode {
  /// Kullanıcı adı başka biri tarafından kullanılıyor (bağlantı kapatılır).
  static const String nameTaken = 'name_taken';

  /// Kullanıcı adı boş, çok uzun ya da geçersiz (bağlantı kapatılır).
  static const String invalidName = 'invalid_name';

  /// `join` gönderilmeden başka mesaj gönderildi.
  static const String notJoined = 'not_joined';

  /// Özel mesajın alıcısı çevrimiçi değil.
  static const String unknownRecipient = 'unknown_recipient';

  /// Mesaj JSON olarak okunamadı ya da alanları eksik.
  static const String badMessage = 'bad_message';
}

/// Protokoldeki tek bir mesaj.
class ChatMessage {
  ChatMessage({
    required this.type,
    required this.from,
    this.to,
    this.body = '',
    DateTime? ts,
    this.users = const [],
  }) : ts = ts ?? DateTime.now();

  /// İstemcinin odaya katılma isteği.
  factory ChatMessage.join(String username) =>
      ChatMessage(type: MessageType.join, from: username);

  /// Oda mesajı (şifreli metin).
  factory ChatMessage.room({
    required String from,
    required String encryptedBody,
  }) => ChatMessage(type: MessageType.room, from: from, body: encryptedBody);

  /// Özel mesaj (şifreli metin).
  factory ChatMessage.dm({
    required String from,
    required String to,
    required String encryptedBody,
  }) => ChatMessage(
    type: MessageType.dm,
    from: from,
    to: to,
    body: encryptedBody,
  );

  /// Sunucunun gönderdiği hata.
  factory ChatMessage.error(String code, {String? to}) => ChatMessage(
    type: MessageType.error,
    from: serverName,
    to: to,
    body: code,
  );

  /// Sunucunun gönderdiği çevrimiçi listesi.
  factory ChatMessage.userList(List<String> users) => ChatMessage(
    type: MessageType.users,
    from: serverName,
    users: List.unmodifiable(users),
  );

  /// Sunucunun gönderdiği ayrılma bildirimi.
  factory ChatMessage.leave(String username) =>
      ChatMessage(type: MessageType.leave, from: username);

  /// Sunucudan gelen mesajlarda `from` değeri. Kullanıcı adı olarak alınamaz.
  static const String serverName = '#sunucu';

  final MessageType type;

  /// Gönderen kullanıcı adı. Sunucu, istemcinin yazdığı değeri YOK SAYAR ve
  /// bağlantıya kayıtlı adı yazar (başkası adına mesaj gönderilemesin).
  final String from;

  /// Yalnızca `dm` (zorunlu) ve isteğe bağlı olarak `error` için alıcı.
  final String? to;

  /// Şifreli metin (room/dm) ya da hata kodu (error). Diğer türlerde boş.
  final String body;

  /// Gönderilme zamanı.
  final DateTime ts;

  /// Yalnızca `users` türünde dolu.
  final List<String> users;

  Map<String, dynamic> toJson() => {
    'type': type.name,
    'from': from,
    if (to != null) 'to': to,
    if (body.isNotEmpty) 'body': body,
    'ts': ts.millisecondsSinceEpoch,
    if (type == MessageType.users) 'users': users,
  };

  /// WebSocket'e yazılacak metin.
  String encode() => jsonEncode(toJson());

  /// JSON nesnesinden mesaj üretir. Hatalı girdide [FormatException] fırlatır.
  factory ChatMessage.fromJson(Map<String, dynamic> json) {
    final typeName = json['type'];
    final type = MessageType.values
        .where((t) => t.name == typeName)
        .firstOrNull;
    if (type == null) {
      throw FormatException('Bilinmeyen mesaj türü: $typeName');
    }

    final from = json['from'];
    if (from is! String || from.isEmpty) {
      throw const FormatException('"from" alanı eksik.');
    }

    final to = json['to'];
    if (to != null && to is! String) {
      throw const FormatException('"to" alanı metin olmalı.');
    }
    if (type == MessageType.dm && (to == null || (to as String).isEmpty)) {
      throw const FormatException('Özel mesajda "to" alanı zorunludur.');
    }

    final body = json['body'] ?? '';
    if (body is! String) {
      throw const FormatException('"body" alanı metin olmalı.');
    }
    if ((type == MessageType.room ||
            type == MessageType.dm ||
            type == MessageType.error) &&
        body.isEmpty) {
      throw FormatException('"${type.name}" mesajında "body" boş olamaz.');
    }

    final ts = json['ts'];
    final users = json['users'] ?? const [];
    if (users is! List || users.any((u) => u is! String)) {
      throw const FormatException('"users" alanı metin listesi olmalı.');
    }

    return ChatMessage(
      type: type,
      from: from,
      to: to as String?,
      body: body,
      ts: ts is int ? DateTime.fromMillisecondsSinceEpoch(ts) : null,
      users: List.unmodifiable(users.cast<String>()),
    );
  }

  /// WebSocket'ten gelen metni çözer. Hatalı girdide [FormatException] fırlatır.
  static ChatMessage decode(String data) {
    final Object? json;
    try {
      json = jsonDecode(data);
    } on FormatException {
      throw const FormatException('Mesaj geçerli bir JSON değil.');
    }
    if (json is! Map<String, dynamic>) {
      throw const FormatException('Mesaj bir JSON nesnesi olmalı.');
    }
    return ChatMessage.fromJson(json);
  }

  /// Aynı mesajı bazı alanları değiştirerek kopyalar (sunucu `from` alanını
  /// kayıtlı adla değiştirirken kullanır).
  ChatMessage copyWith({String? from, DateTime? ts}) => ChatMessage(
    type: type,
    from: from ?? this.from,
    to: to,
    body: body,
    ts: ts ?? this.ts,
    users: users,
  );

  @override
  String toString() => 'ChatMessage(${encode()})';
}

/// Kullanıcı adını kontrol eder. Geçerliyse `null`, değilse [ErrorCode] döner.
/// Sunucu (join kabulü) ve giriş ekranı aynı kuralı kullanır.
String? validateUsername(String name) {
  final trimmed = name.trim();
  if (trimmed.isEmpty || trimmed != name) return ErrorCode.invalidName;
  if (trimmed.length > kMaxUsernameLength) return ErrorCode.invalidName;
  if (trimmed.startsWith('#'))
    return ErrorCode.invalidName; // '#sunucu' ayrılmış
  return null;
}
