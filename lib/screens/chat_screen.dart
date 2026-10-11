
import 'package:flutter/material.dart';
import '../crypto/playfair_cipher.dart';
import '../network/socket_service.dart';

class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key});

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final TextEditingController _controller = TextEditingController();

  final SocketService _server = SocketService();
  final SocketService _client = SocketService();

  late final PlayfairCipher _senderCipher;
  late final PlayfairCipher _receiverCipher;

  String _encryptedMessage = '';
  String _decryptedMessage = '';
  String _status = 'Bağlanıyor...';
  bool _connected = false;

  @override
  void initState() {
    super.initState();

    final key = PlayfairKeyGenerator().generateKey();
    _senderCipher = PlayfairCipher(key);
    _receiverCipher = PlayfairCipher(key);

    _startConnection();
  }

  Future<void> _startConnection() async {
    try {
      await _server.startServer(
        port: 5050,
        onMessage: (message) {
          final decrypted = _receiverCipher.decrypt(message);

          if (!mounted) return;
          setState(() {
            _encryptedMessage = message;
            _decryptedMessage = decrypted;
          });
        },
      );

      await _client.connect(
        ipAddress: '127.0.0.1',
        port: 5050,
        onMessage: (message) {},
      );

      if (!mounted) return;
      setState(() {
        _connected = true;
        _status = 'Localhost bağlantısı kuruldu';
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _status = 'Bağlantı hatası: $error';
      });
    }
  }

  void _sendMessage() {
    final message = _controller.text;

    if (message.isEmpty || !_connected) return;

    try {
      final encrypted = _senderCipher.encrypt(message);

      setState(() {
        _encryptedMessage = encrypted;
        _decryptedMessage = 'Mesaj bekleniyor...';
      });

      _client.sendMessage(encrypted);
    } catch (error) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Mesaj gönderilemedi: $error')),
      );
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    _client.close();
    _server.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Şifreli Mesajlaşma'),
      ),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(_status),
            const SizedBox(height: 24),

            TextField(
              controller: _controller,
              decoration: const InputDecoration(
                labelText: 'Mesajınızı yazın',
                border: OutlineInputBorder(),
              ),
            ),

            const SizedBox(height: 12),

            ElevatedButton(
              onPressed: _connected ? _sendMessage : null,
              child: const Text('Şifrele ve Gönder'),
            ),

            const SizedBox(height: 30),

            const Text(
              'Şifrelenmiş Mesaj:',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            SelectableText(_encryptedMessage),

            const SizedBox(height: 24),

            const Text(
              'Çözülmüş Mesaj:',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            SelectableText(_decryptedMessage),
          ],
        ),
      ),
    );
  }
}
