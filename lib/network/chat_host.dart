// Masaüstünde/mobilde gerçek sunucu (ws_server.dart), web'de yer tutucu
// (ws_server_stub.dart) kullanılır. Ekranlar sunucuyu bu dosyadan içe aktarır.
export 'ws_server_stub.dart' if (dart.library.io) 'ws_server.dart';
