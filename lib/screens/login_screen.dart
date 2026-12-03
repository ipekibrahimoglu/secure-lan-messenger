import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

import '../network/chat_host.dart' show localIpAddresses;
import '../protocol/chat_connection.dart';
import '../protocol/message.dart';
import 'chat_controller.dart';
import 'chat_widgets.dart';
import 'lobby_screen.dart';

/// Giriş ekranı: kullanıcı adı ve sunucu adresi alınır, odaya bağlanılır.
///
/// Şifreleme anahtarı herkeste aynıdır ([kSharedPassphrase]); parola sorulmaz.
class LoginScreen extends StatefulWidget {
  const LoginScreen({
    super.key,
    required this.createConnection,
    this.startServer,
  });

  /// Her girişte yeni bir bağlantı nesnesi üretir (FakeConnection ya da ChatClient).
  final ChatConnection Function() createConnection;

  /// Bu cihazda sunucuyu başlatır. Verilmezse (ya da tarayıcıda) "Sunucu ol" seçeneği gizlenir.
  final Future<void> Function()? startServer;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _usernameController = TextEditingController();
  final _ipController = TextEditingController(text: '127.0.0.1');

  // true: bu cihaz sunucuyu başlatır ve kendine 127.0.0.1 üzerinden bağlanır.
  bool _isHost = false;
  bool _busy = false;

  // "Sunucu ol" açılınca bu cihazın IP adresleri burada tutulur.
  List<String>? _myAddresses;

  bool get _canHost => !kIsWeb && widget.startServer != null;

  Future<void> _setHost(bool value) async {
    setState(() => _isHost = value);
    if (!value || _myAddresses != null) return;

    final addresses = await localIpAddresses();
    if (mounted) setState(() => _myAddresses = addresses);
  }

  Future<void> _join() async {
    final username = _usernameController.text.trim();
    final host = _isHost ? '127.0.0.1' : _ipController.text.trim();

    if (username.isEmpty || host.isEmpty) {
      _showMessage('Lütfen tüm alanları doldurun!');
      return;
    }

    final nameError = validateUsername(username);
    if (nameError != null) {
      _showMessage(errorText(nameError));
      return;
    }

    setState(() => _busy = true);
    final controller = ChatController(connection: widget.createConnection());

    // Hata mesajını doğru seçebilmek için hangi adımda olduğumuzu izliyoruz.
    var startingServer = _isHost;

    try {
      if (_isHost) await widget.startServer!();
      startingServer = false;
      await controller.connect(host: host, username: username);
    } catch (error) {
      controller.dispose();
      // Ham istisna kullanıcıya değil, geliştiriciye.
      debugPrint('Bağlantı hatası: $error');
      if (!mounted) return;
      setState(() => _busy = false);
      _showMessage(
        startingServer
            ? serverStartErrorText(error)
            : connectionErrorText(error),
        duration: const Duration(seconds: 6),
      );
      return;
    }

    if (!mounted) {
      controller.dispose();
      return;
    }
    setState(() => _busy = false);

    // Lobi kapanınca (çıkış ya da ad hatası) bu ekrana geri dönülür.
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => LobbyScreen(controller: controller)),
    );
  }

  void _showMessage(String message, {Duration? duration}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        duration: duration ?? const Duration(seconds: 4),
      ),
    );
  }

  @override
  void dispose() {
    _usernameController.dispose();
    _ipController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Şifreli Mesajlaşma - Giriş')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.all(24),
            children: [
              TextField(
                controller: _usernameController,
                maxLength: kMaxUsernameLength,
                decoration: const InputDecoration(
                  labelText: 'Kullanıcı Adınız (Rumuz)',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.person),
                ),
              ),
              const SizedBox(height: 8),
              if (_canHost)
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Sunucu ol'),
                  subtitle: const Text(
                    'Açıksa bu cihaz sunucuyu başlatır; kapalıysa IP adresindeki sunucuya bağlanır.',
                  ),
                  value: _isHost,
                  onChanged: _busy ? null : _setHost,
                ),
              if (_isHost && _myAddresses != null)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.wifi),
                  title: Text(
                    _myAddresses!.isEmpty
                        ? 'Bu cihazın IP adresi bulunamadı.'
                        : 'Bu cihazın IP adresi: ${_myAddresses!.join(', ')}',
                  ),
                  subtitle: const Text(
                    'Diğer cihazlar "Sunucu IP Adresi" alanına bunu yazarak bağlanır.',
                  ),
                ),
              if (!_isHost) ...[
                const SizedBox(height: 8),
                TextField(
                  controller: _ipController,
                  decoration: const InputDecoration(
                    labelText: 'Sunucu IP Adresi',
                    border: OutlineInputBorder(),
                    prefixIcon: Icon(Icons.lan),
                  ),
                ),
              ],
              const SizedBox(height: 24),
              ElevatedButton(
                onPressed: _busy ? null : _join,
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.all(16),
                ),
                child: _busy
                    ? const SizedBox.square(
                        dimension: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text(
                        'Sohbete Katıl',
                        style: TextStyle(fontSize: 16),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
