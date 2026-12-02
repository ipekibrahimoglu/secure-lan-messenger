import 'dart:async';

import 'package:flutter/material.dart';

import '../protocol/message.dart';
import 'chat_controller.dart';

/// Sunucudan gelen hata kodunu kullanıcıya gösterilecek Türkçe metne çevirir.
String errorText(String code) => switch (code) {
  ErrorCode.nameTaken => 'Bu kullanıcı adı başka biri tarafından kullanılıyor.',
  ErrorCode.invalidName =>
    'Kullanıcı adı boş olamaz, en fazla $kMaxUsernameLength karakter olmalı ve # ile başlamamalı.',
  ErrorCode.notJoined => 'Sunucuya katılım tamamlanmadan mesaj gönderildi.',
  ErrorCode.unknownRecipient => 'Alıcı çevrimiçi değil, mesaj iletilemedi.',
  ErrorCode.badMessage => 'Sunucu mesajı okuyamadı.',
  _ => 'Sunucu hatası: $code',
};

/// Kullanıcı adı hatası mı? (Bu hatalarda sunucu bağlantıyı kapatır, girişe dönülür.)
bool isNameError(String code) =>
    code == ErrorCode.nameTaken || code == ErrorCode.invalidName;

/// Sunucuya bağlanılamadığında gösterilecek anlaşılır metin.
///
/// Ham istisna metni (`WebSocketChannelException: ...`) kullanıcıya gösterilmez;
/// çağıran taraf onu [debugPrint] ile konsola yazar.
String connectionErrorText(Object error) {
  final detail = error.toString().toLowerCase();

  if (error is TimeoutException || detail.contains('timed out')) {
    return 'Sunucu yanıt vermedi. Aynı ağda olduğunuzdan ve IP adresinin doğru '
        'olduğundan emin olun.';
  }

  if (detail.contains('failed host lookup') ||
      detail.contains('no such host') ||
      detail.contains('invalid argument')) {
    return 'Sunucu adresi geçersiz. IP adresini kontrol edin '
        '(örnek: 192.168.1.20).';
  }

  return 'Sunucuya ulaşılamadı. Sunucunun açık olduğundan, IP adresinin doğru '
      'olduğundan ve aynı ağda olduğunuzdan emin olun.';
}

/// "Sunucu ol" seçiliyken sunucu başlatılamadığında gösterilecek metin.
String serverStartErrorText(Object error) {
  final detail = error.toString().toLowerCase();

  // Portu başka bir süreç tutuyor (Windows 10048, Linux 98, macOS 48).
  if (detail.contains('already in use') ||
      detail.contains('only one usage') ||
      detail.contains('10048') ||
      detail.contains('errno = 98') ||
      detail.contains('errno = 48')) {
    return 'Port $kChatPort zaten kullanılıyor. Uygulamanın açık başka bir '
        'kopyası varsa kapatıp tekrar deneyin.';
  }

  return 'Sunucu başlatılamadı. Güvenlik duvarı $kChatPort portunu engelliyor '
      'olabilir.';
}

/// Mesaj listesi: en yeni mesaj altta, liste kendiliğinden aşağıda kalır.
class MessageList extends StatelessWidget {
  const MessageList({
    super.key,
    required this.entries,
    this.showSender = true,
    this.emptyText = 'Henüz mesaj yok.',
  });

  final List<ChatEntry> entries;
  final bool showSender;
  final String emptyText;

  @override
  Widget build(BuildContext context) {
    if (entries.isEmpty) {
      return Center(child: Text(emptyText));
    }

    return ListView.separated(
      reverse: true,
      itemCount: entries.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (_, index) {
        final entry = entries[entries.length - 1 - index];
        return MessageBubble(
          key: ObjectKey(entry),
          entry: entry,
          showSender: showSender,
        );
      },
    );
  }
}

/// Tek bir mesaj balonu. Gelen mesajlar önce şifreli görünür; "Çöz" ile düz metne geçilir.
class MessageBubble extends StatefulWidget {
  const MessageBubble({super.key, required this.entry, this.showSender = true});

  final ChatEntry entry;
  final bool showSender;

  @override
  State<MessageBubble> createState() => _MessageBubbleState();
}

class _MessageBubbleState extends State<MessageBubble> {
  // Kendi mesajlarım düz metin, gelenler şifreli başlar.
  late bool _showPlain = widget.entry.mine;

  @override
  Widget build(BuildContext context) {
    final entry = widget.entry;
    final theme = Theme.of(context);
    final canDecrypt = entry.plain != null;

    final String text;
    if (_showPlain && canDecrypt) {
      text = entry.plain!;
    } else if (_showPlain) {
      text = entry.error ?? 'Çözülemedi.';
    } else {
      text = entry.encrypted;
    }

    return Align(
      alignment: entry.mine ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: Card(
          color: entry.mine
              ? theme.colorScheme.primaryContainer
              : theme.colorScheme.surfaceContainerHighest,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (widget.showSender)
                  Text(
                    entry.mine ? 'Ben' : entry.from,
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                if (widget.showSender) const SizedBox(height: 4),
                SelectableText(
                  text,
                  style: _showPlain
                      ? null
                      : TextStyle(
                          fontSize: 12,
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(_time(entry.ts), style: theme.textTheme.labelSmall),
                    const SizedBox(width: 8),
                    TextButton.icon(
                      onPressed: () => setState(() => _showPlain = !_showPlain),
                      icon: Icon(
                        _showPlain ? Icons.lock : Icons.lock_open,
                        size: 16,
                      ),
                      label: Text(_showPlain ? 'Şifreli göster' : 'Çöz'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  static String _time(DateTime ts) =>
      '${ts.hour.toString().padLeft(2, '0')}:${ts.minute.toString().padLeft(2, '0')}';
}

/// Mesaj yazma kutusu ve gönder düğmesi.
///
/// [onSend] alfabe dışı karakterde [ArgumentError] fırlatırsa uyarı gösterilir
/// ve yazılan metin silinmez.
class MessageComposer extends StatefulWidget {
  const MessageComposer({
    super.key,
    required this.enabled,
    required this.onSend,
    this.hint = 'Mesajınızı yazın',
  });

  final bool enabled;
  final void Function(String text) onSend;
  final String hint;

  @override
  State<MessageComposer> createState() => _MessageComposerState();
}

class _MessageComposerState extends State<MessageComposer> {
  final _controller = TextEditingController();

  void _submit() {
    final text = _controller.text.trim();
    if (text.isEmpty || !widget.enabled) return;

    try {
      widget.onSend(text);
      _controller.clear();
    } on ArgumentError catch (error) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Mesaj gönderilemedi: ${error.message}')),
      );
    } on StateError catch (error) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Mesaj gönderilemedi: ${error.message}')),
      );
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: TextField(
            controller: _controller,
            enabled: widget.enabled,
            onSubmitted: (_) => _submit(),
            decoration: InputDecoration(
              labelText: widget.hint,
              border: const OutlineInputBorder(),
            ),
          ),
        ),
        const SizedBox(width: 8),
        IconButton.filled(
          tooltip: 'Şifrele ve Gönder',
          onPressed: widget.enabled ? _submit : null,
          icon: const Icon(Icons.send),
        ),
      ],
    );
  }
}
