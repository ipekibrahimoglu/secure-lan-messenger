import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import '../crypto/playfair_key_generator.dart';
import 'chat_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _usernameController = TextEditingController();
  final _ipController = TextEditingController(text: '127.0.0.1');
  final _passphraseController = TextEditingController(text: 'TRAKYA');

  // true: bu cihaz sunucu olur; false: verilen IP'deki sunucuya bağlanır.
  bool _isHost = false;

  // Parola alanı varsayılan olarak gizli; göz ikonuyla gösterilir.
  bool _passphraseHidden = true;

  void _girisYap() {
    final username = _usernameController.text.trim();
    final ip = _ipController.text.trim();
    final passphrase = _passphraseController.text.trim();

    if (username.isEmpty || passphrase.isEmpty || (!_isHost && ip.isEmpty)) {
      _showMessage('Lütfen tüm alanları doldurun!');
      return;
    }

    // Parolanın Playfair alfabesinde olduğunu sohbete geçmeden kontrol et.
    try {
      playfairKeyFromPassphrase(passphrase);
    } on ArgumentError catch (error) {
      _showMessage(error.message.toString());
      return;
    }

    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (context) => ChatScreen(
          username: username,
          passphrase: passphrase,
          isHost: _isHost,
          peerAddress: _isHost ? null : ip,
        ),
      ),
    );
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  @override
  void dispose() {
    _usernameController.dispose();
    _ipController.dispose();
    _passphraseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Şifreli Mesajlaşma - Giriş')),
      body: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _usernameController,
              decoration: const InputDecoration(
                labelText: 'Kullanıcı Adınız (Rumuz)',
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.person),
              ),
            ),
            const SizedBox(height: 16),
            // Tarayıcı sunucu olamaz; "Sunucu ol" yalnızca masaüstünde gösterilir.
            if (!kIsWeb)
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Sunucu ol'),
                subtitle: const Text(
                  'Açıksa bu cihaz bağlantıyı bekler; kapalıysa IP adresindeki sunucuya bağlanır.',
                ),
                value: _isHost,
                onChanged: (value) => setState(() => _isHost = value),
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
            const SizedBox(height: 16),
            TextField(
              controller: _passphraseController,
              obscureText: _passphraseHidden,
              autocorrect: false,
              enableSuggestions: false,
              decoration: InputDecoration(
                labelText: 'Ortak Parola (Playfair anahtarı)',
                border: const OutlineInputBorder(),
                prefixIcon: const Icon(Icons.key),
                suffixIcon: IconButton(
                  tooltip: _passphraseHidden ? 'Parolayı göster' : 'Parolayı gizle',
                  icon: Icon(
                    _passphraseHidden ? Icons.visibility : Icons.visibility_off,
                  ),
                  onPressed: () =>
                      setState(() => _passphraseHidden = !_passphraseHidden),
                ),
              ),
            ),
            const SizedBox(height: 24),
            ElevatedButton(
              onPressed: _girisYap,
              style: ElevatedButton.styleFrom(padding: const EdgeInsets.all(16)),
              child: const Text('Sohbete Katıl', style: TextStyle(fontSize: 16)),
            ),
          ],
        ),
      ),
    );
  }
}
