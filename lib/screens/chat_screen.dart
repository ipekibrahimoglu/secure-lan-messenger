import 'package:flutter/material.dart';

import '../crypto/playfair_cipher.dart';
import '../crypto/playfair_key_generator.dart';
import '../network/chat_host.dart';
import '../network/chat_transport.dart';
import '../network/ws_client.dart';
import '../network/network_config.dart';

// Ekranda gösterilen tek bir mesaj (gönderilen ya da alınan).
class _ChatEntry {
  _ChatEntry({
    required this.mine,
    required this.encrypted,
    required this.plain,
    required this.showPlain,
  });

  final bool mine;
  final String encrypted;
  final String plain;

  // true: düz metin görünür, false: yalnızca şifreli görünür.
  bool showPlain;
}

class ChatScreen extends StatefulWidget {
  const ChatScreen({
    super.key,
    required this.username,
    required this.passphrase,
    required this.isHost,
    this.peerAddress,
  }) : assert(
         isHost || peerAddress != null,
         'İstemci modunda sunucu adresi gerekir.',
       );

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
          port: kDefaultPort,
          onMessage: _onMessageReceived,
          webRoot: 'build/web',
        );
        _setStatus(
          'Karşı tarafın bağlanması bekleniyor (port $kDefaultPort)...',
        );
      } else {
        final client = ChatClient(onConnectionChanged: _onConnectionChanged);
        _transport = client;
        await client.connect(
          host: widget.peerAddress!,
          port: kDefaultPort,
          onMessage: _onMessageReceived,
        );
      }
    } catch (error) {
      _setStatus('Bağlantı hatası: $error');
    }
  }

  void _onConnectionChanged(int connectionCount) {
    if (!mounted) return;

    setState(() {
      _connected = connectionCount > 0;
      _status = _connected
          ? 'Bağlı ($connectionCount karşı taraf)'
          : 'Bağlantı kesildi';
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
      _entries.add(
        _ChatEntry(mine: false, encrypted: encrypted, plain: plain, showPlain: false),
      );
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
        _entries.add(
          _ChatEntry(mine: true, encrypted: encrypted, plain: text, showPlain: true),
        );
        _controller.clear();
      });
    } catch (error) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Mesaj gönderilemedi: $error')));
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
            SelectableText(
              entry.showPlain ? entry.plain : entry.encrypted,
              style: entry.showPlain
                  ? null
                  : TextStyle(
                      fontSize: 12,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
            ),
            const SizedBox(height: 6),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: () => setState(() => entry.showPlain = !entry.showPlain),
                icon: Icon(entry.showPlain ? Icons.lock : Icons.lock_open, size: 18),
                label: Text(entry.showPlain ? 'Tekrar şifrele' : 'Çöz'),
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
      appBar: AppBar(title: Text('Şifreli Mesajlaşma - ${widget.username}')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(_status),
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
