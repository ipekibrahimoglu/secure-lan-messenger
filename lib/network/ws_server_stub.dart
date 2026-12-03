/// Web derlemesi için yer tutucu. Tarayıcı sunucu olamaz; bu sınıf yalnızca
/// derlemenin hata vermemesi için vardır ve kullanılırsa açık bir hata verir.
class ChatServer {
  ChatServer({void Function(String line)? onLog});

  int? get boundPort => null;

  bool get isRunning => false;

  List<String> get onlineUsers => const [];

  Future<void> start({int port = 0, String? webRoot, Object? address}) {
    throw UnsupportedError('Tarayıcıdan sunucu başlatılamaz.');
  }

  Future<void> close() async {}
}

/// Tarayıcıda ağ arayüzleri okunamaz; boş liste döner.
Future<List<String>> localIpAddresses() async => const [];
