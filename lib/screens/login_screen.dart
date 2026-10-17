import 'package:flutter/material.dart';
import '../network/socket_service.dart';
import 'chat_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _usernameController = TextEditingController();
  final _ipController = TextEditingController(text: '127.0.0.1'); // veya yerel ağ IP'si
  final _keyController = TextEditingController(text: 'TRAKYA');
  bool _isLoading = false;

  void _girisYap() async {
    final username = _usernameController.text.trim();
    final ip = _ipController.text.trim();
    final key = _keyController.text.trim();

    if (username.isEmpty || ip.isEmpty || key.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Lütfen tüm alanları doldurun!')),
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      final socketService = SocketService();
      
      // Sunucuya bağlan ve 'hello' paketini fırlat
      await socketService.connect(
        ipAddress: ip,
        port: 4040,
        username: username,
      );

      if (!mounted) return;

      // Bağlantı başarılı ise Sohbet Ekranına geç
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (context) => ChatScreen(
            username: username,
            secretKey: key,
            socketService: socketService,
          ),
        ),
      );
    } catch (e) {
      setState(() => _isLoading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Bağlantı hatası: $e')),
      );
    }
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
            TextField(
              controller: _ipController,
              decoration: const InputDecoration(
                labelText: 'Sunucu IP Adresi',
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.lan),
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _keyController,
              decoration: const InputDecoration(
                labelText: 'Playfair Anahtarı',
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.key),
              ),
            ),
            const SizedBox(height: 24),
            ElevatedButton(
              onPressed: _isLoading ? null : _girisYap,
              style: ElevatedButton.styleFrom(padding: const EdgeInsets.all(16)),
              child: _isLoading
                  ? const CircularProgressIndicator(color: Colors.white)
                  : const Text('Ağa Katıl ("Ben Geldim")', style: TextStyle(fontSize: 16)),
            ),
          ],
        ),
      ),
    );
  }
}