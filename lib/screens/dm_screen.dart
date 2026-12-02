import 'dart:async';

import 'package:flutter/material.dart';

import 'chat_controller.dart';
import 'chat_widgets.dart';

/// İki kişi arasındaki özel sohbet. Mesajlar sunucu tarafından yalnızca
/// [peer] kişisine iletilir. Ekran açıkken gelen mesajlar okunmuş sayılır.
///
/// Bağlantının sahibi oda ekranıdır; bu ekran kapanınca bağlantı açık kalır.
class DmScreen extends StatefulWidget {
  const DmScreen({super.key, required this.controller, required this.peer});

  final ChatController controller;
  final String peer;

  @override
  State<DmScreen> createState() => _DmScreenState();
}

class _DmScreenState extends State<DmScreen> {
  ChatController get _chat => widget.controller;

  @override
  void initState() {
    super.initState();
    _chat.addListener(_onChatChanged);
    _markReadLater();
  }

  void _onChatChanged() {
    if (!mounted) return;
    _markReadLater();

    // Bu ekran öndeyken sunucu hatalarını burada göster.
    final error = _chat.lastError;
    if (error == null || isNameError(error))
      return; // ad hatalarını oda ekranı yönetir
    if (ModalRoute.of(context)?.isCurrent != true) return;

    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(errorText(error))));
    scheduleMicrotask(() {
      if (mounted) _chat.clearError();
    });
  }

  // Dinleyici içinden tekrar bildirim göndermemek için sonraya bırakılır.
  void _markReadLater() {
    if (_chat.unreadCount(widget.peer) == 0) return;
    scheduleMicrotask(() {
      if (mounted) _chat.markRead(widget.peer);
    });
  }

  @override
  void dispose() {
    _chat.removeListener(_onChatChanged);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final peer = widget.peer;

    return ListenableBuilder(
      listenable: _chat,
      builder: (context, _) {
        final online = _chat.isConnected && _chat.users.contains(peer);

        return Scaffold(
          appBar: AppBar(title: Text(online ? peer : '$peer (çevrimdışı)')),
          body: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Bu mesajlar yalnızca $peer kişisine iletilir.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 12),
                Expanded(
                  child: MessageList(
                    entries: _chat.dmEntries(peer),
                    showSender: false,
                    emptyText: '$peer ile henüz mesaj yok.',
                  ),
                ),
                const SizedBox(height: 12),
                MessageComposer(
                  enabled: online,
                  onSend: (text) => _chat.sendDm(peer, text),
                  hint: online
                      ? '$peer kişisine özel mesaj'
                      : '$peer çevrimdışı',
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
