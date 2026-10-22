import 'dart:async';

import 'package:flutter/material.dart';
import '../crypto/playfair_cipher.dart';
import '../crypto/playfair_key_generator.dart';
import '../network/chat_host.dart';
import '../network/chat_transport.dart';
import '../network/ws_client.dart';
import 'login_screen.dart';

// Sunucu ve istemci aynı portu kullanır.
const int _chatPort = 5050;

// Ekranda gösterilen tek bir mesaj (gönderilen ya da alınan).
class _ChatEntry {
  const _ChatEntry({
    required this.mine,
    required this.encrypted,
    required this.plain,
  });

  final bool mine;
  final String encrypted;
  final String plain;
}

class ChatScreen extends StatefulWidget {
  const ChatScreen({
    super.key,
    required this.username,
    required this.passphrase,
    required this.isHost,
    this.peerAddress,
  }) : assert(isHost || peerAddress != null, 'İstemci modunda sunucu adresi gerekir.');

  final String username;
  final String passphrase;

  // true: bu cihaz sunucu olur ve karşı tarafın bağlanmasını bekler.
  final bool isHost;

  // İstemci modunda bağlanılacak sunucunun IP adresi.
  final String? peerAddress;

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final TextEditingController _controller = TextEditingController();

  late final PlayfairCipher _cipher;
  // Sunucu ya da istemci; bağlantı kurulunca atanır.
  ChatTransport? _transport;

  final List<_ChatEntry> _entries = [];

  String _status = 'Bağlanıyor...';
  bool _connected = false;

  // Bağlantı kurulamadıysa ya da koptuysa "Giriş ekranına dön" butonu gösterilir.
  bool _failed = false;

  @override
  void initState() {
    super.initState();

    // Parola giriş ekranında doğrulandığı için burada hata beklenmez.
    _cipher = PlayfairCipher(playfairKeyFromPassphrase(widget.passphrase));

    _startConnection();
  }

  Future<void> _startConnection() async {
    try {
      if (widget.isHost) {
        final host = ChatHost(onConnectionChanged: _onConnectionChanged);
        _transport = host;
        await host.start(
          port: _chatPort,
          onMessage: _onMessageReceived,
          webRoot: 'build/web',
        );
        _setStatus('Karşı tarafın bağlanması bekleniyor (port $_chatPort)...');
      } else {
        final client = ChatClient(onConnectionChanged: _onConnectionChanged);
        _transport = client;
        await client.connect(
          host: widget.peerAddress!,
          port: _chatPort,
          onMessage: _onMessageReceived,
        );
      }
    } on TimeoutException {
      _setFailed(
        'Sunucu bulunamadı (${widget.peerAddress}:$_chatPort). '
        'Sunucunun açık olduğunu ve IP adresinin doğru olduğunu kontrol edin.',
      );
    } catch (error) {
      _setFailed('Bağlantı hatası: $error');
    }
  }

  void _setFailed(String status) {
    if (!mounted) return;
    setState(() {
      _status = status;
      _failed = true;
    });
  }

  void _backToLogin() {
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (context) => const LoginScreen()),
    );
  }

  void _onConnectionChanged(int connectionCount) {
    if (!mounted) return;

    setState(() {
      _connected = connectionCount > 0;
      _status = _connected
          ? 'Bağlı ($connectionCount karşı taraf)'
          : 'Bağlantı kesildi';
      // İstemci sunucuyu kaybederse geri dönüş butonunu göster.
      _failed = !_connected && !widget.isHost;
    });
  }

  void _onMessageReceived(String encrypted) {
    String plain;
    try {
      plain = _cipher.decrypt(encrypted);
    } catch (error) {
      plain = 'Çözülemedi: $error';
    }

    if (!mounted) return;
    setState(() {
      _entries.add(_ChatEntry(mine: false, encrypted: encrypted, plain: plain));
    });
  }

  void _setStatus(String status) {
    if (!mounted) return;
    setState(() => _status = status);
  }

  void _sendMessage() {
    final text = _controller.text.trim();

    if (text.isEmpty || !_connected) return;

    try {
      final encrypted = _cipher.encrypt(text);
      _transport?.sendMessage(encrypted);

      setState(() {
        _entries.add(_ChatEntry(mine: true, encrypted: encrypted, plain: text));
        _controller.clear();
      });
    } catch (error) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Mesaj gönderilemedi: $error')),
      );
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    _transport?.close();
    super.dispose();
  }

  Widget _buildEntry(_ChatEntry entry) {
    final theme = Theme.of(context);

    return Card(
      color: entry.mine
          ? theme.colorScheme.primaryContainer
          : theme.colorScheme.surfaceContainerHighest,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              entry.mine ? 'Ben' : 'Karşı taraf',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 4),
            SelectableText(entry.plain),
            const SizedBox(height: 6),
            SelectableText(
              'Şifreli: ${entry.encrypted}',
              style: TextStyle(
                fontSize: 12,
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Şifreli Mesajlaşma - ${widget.username}'),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              _status,
              style: _failed
                  ? TextStyle(color: Theme.of(context).colorScheme.error)
                  : null,
            ),
            if (_failed) ...[
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerLeft,
                child: OutlinedButton.icon(
                  onPressed: _backToLogin,
                  icon: const Icon(Icons.arrow_back),
                  label: const Text('Giriş ekranına dön'),
                ),
              ),
            ],
            const SizedBox(height: 12),

            Expanded(
              child: _entries.isEmpty
                  ? const Center(child: Text('Henüz mesaj yok.'))
                  : ListView.separated(
                      itemCount: _entries.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (_, index) => _buildEntry(_entries[index]),
                    ),
            ),

            const SizedBox(height: 12),

            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _controller,
                    onSubmitted: (_) => _sendMessage(),
                    decoration: const InputDecoration(
                      labelText: 'Mesajınızı yazın',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filled(
                  tooltip: 'Şifrele ve Gönder',
                  onPressed: _connected ? _sendMessage : null,
                  icon: const Icon(Icons.send),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
