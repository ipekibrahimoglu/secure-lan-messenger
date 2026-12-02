import 'dart:async';

import 'package:flutter/material.dart';

import 'chat_controller.dart';
import 'chat_widgets.dart';
import 'dm_screen.dart';

/// Ortak sohbet odası: herkesin gördüğü mesajlar ve çevrimiçi kullanıcı listesi.
///
/// Geniş ekranda liste sağda sabit durur; dar ekranda (telefon, küçük pencere)
/// sağ üstteki düğmeyle açılan yan menüdedir. Bir kullanıcıya dokununca o
/// kişiyle özel sohbet açılır.
///
/// Bağlantının sahibi lobi ekranıdır (bkz. LobbyScreen); bu ekran kapanınca
/// bağlantı kapanmaz, lobiye dönülür.
class RoomScreen extends StatefulWidget {
  const RoomScreen({super.key, required this.controller});

  final ChatController controller;

  @override
  State<RoomScreen> createState() => _RoomScreenState();
}

class _RoomScreenState extends State<RoomScreen> {
  ChatController get _chat => widget.controller;

  @override
  void initState() {
    super.initState();
    _chat.addListener(_onChatChanged);
    _markReadLater();
  }

  // Sunucu hatalarını gösterir. Özel sohbet açıksa hatayı o ekran gösterir.
  void _onChatChanged() {
    if (!mounted) return;
    _markReadLater();

    // Ad hataları lobi ekranında yönetilir; onlar bağlanır bağlanmaz gelir.
    final error = _chat.lastError;
    if (error == null || isNameError(error)) return;
    if (ModalRoute.of(context)?.isCurrent != true) return;

    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(errorText(error))));

    // Dinleyici içinden tekrar bildirim göndermemek için sonraya bırakılır.
    scheduleMicrotask(() {
      if (mounted) _chat.clearError();
    });
  }

  // Oda ekranı açıkken gelen mesajlar okunmuş sayılır.
  void _markReadLater() {
    if (_chat.roomUnread == 0) return;
    scheduleMicrotask(() {
      if (mounted) _chat.markRoomRead();
    });
  }

  void _openDm(String peer, {bool fromDrawer = false}) {
    if (fromDrawer) Navigator.of(context).pop(); // yan menüyü kapat
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => DmScreen(controller: _chat, peer: peer),
      ),
    );
  }

  @override
  void dispose() {
    // Bağlantıyı lobi ekranı kapatır; burada yalnızca dinleyici bırakılır.
    _chat.removeListener(_onChatChanged);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _chat,
      builder: (context, _) {
        final wide = MediaQuery.sizeOf(context).width >= 700;
        final users = _chat.users;
        final totalUnread = users.fold<int>(
          0,
          (sum, u) => sum + _chat.unreadCount(u),
        );

        return Scaffold(
          appBar: AppBar(
            title: Text('Oda - ${_chat.me ?? ''}'),
            actions: [
              if (!wide)
                Builder(
                  builder: (context) => IconButton(
                    tooltip: 'Çevrimiçi kullanıcılar',
                    onPressed: () => Scaffold.of(context).openEndDrawer(),
                    icon: Badge(
                      isLabelVisible: totalUnread > 0,
                      label: Text('$totalUnread'),
                      child: const Icon(Icons.people),
                    ),
                  ),
                ),
            ],
          ),
          endDrawer: wide
              ? null
              : Drawer(
                  child: SafeArea(
                    child: _UserList(
                      chat: _chat,
                      onTap: (peer) => _openDm(peer, fromDrawer: true),
                    ),
                  ),
                ),
          body: Row(
            children: [
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        _chat.isConnected
                            ? 'Bağlı · ${users.length} kişi daha çevrimiçi'
                            : 'Bağlantı yok',
                      ),
                      const SizedBox(height: 12),
                      Expanded(child: MessageList(entries: _chat.roomEntries)),
                      const SizedBox(height: 12),
                      MessageComposer(
                        enabled: _chat.isConnected,
                        onSend: _chat.sendRoom,
                        hint: 'Odaya mesaj yazın',
                      ),
                    ],
                  ),
                ),
              ),
              if (wide) ...[
                const VerticalDivider(width: 1),
                SizedBox(
                  width: 240,
                  child: _UserList(chat: _chat, onTap: _openDm),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

/// Çevrimiçi kullanıcılar ve her biri için okunmamış özel mesaj sayısı.
class _UserList extends StatelessWidget {
  const _UserList({required this.chat, required this.onTap});

  final ChatController chat;
  final void Function(String peer) onTap;

  @override
  Widget build(BuildContext context) {
    final users = chat.users;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: Text(
            'Çevrimiçi (${users.length})',
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ),
        Expanded(
          child: users.isEmpty
              ? const Center(child: Text('Odada başka kimse yok.'))
              : ListView(
                  children: [
                    for (final user in users)
                      ListTile(
                        leading: CircleAvatar(
                          child: Text(user.characters.first.toUpperCase()),
                        ),
                        title: Text(user),
                        subtitle: const Text('Özel mesaj için dokunun'),
                        trailing: chat.unreadCount(user) > 0
                            ? Badge(label: Text('${chat.unreadCount(user)}'))
                            : null,
                        onTap: () => onTap(user),
                      ),
                  ],
                ),
        ),
      ],
    );
  }
}
