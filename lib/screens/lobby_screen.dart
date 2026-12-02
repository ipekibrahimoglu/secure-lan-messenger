import 'dart:async';

import 'package:flutter/material.dart';

import 'chat_controller.dart';
import 'chat_widgets.dart';
import 'dm_screen.dart';
import 'room_screen.dart';

/// Bağlandıktan sonra açılan seçim ekranı: odaya girmek ya da bir kişiyle özel
/// sohbet başlatmak buradan seçilir. Böylece program açılır açılmaz doğrudan
/// odaya girilmez.
///
/// **Bağlantının sahibi bu ekrandır**; kapanınca bağlantı da kapanır ve giriş
/// ekranına dönülür. Oda ve özel sohbet ekranları bunun üstüne açılır,
/// kapanmaları bağlantıyı etkilemez.
///
/// Not: protokolde "odaya girmek" diye ayrı bir adım yoktur. Sunucuya katılan
/// herkes oda mesajlarını alır; bu ekrandayken gelen oda mesajları okunmamış
/// sayılır ve rozetle gösterilir (bkz. [ChatController.roomUnread]).
class LobbyScreen extends StatefulWidget {
  const LobbyScreen({super.key, required this.controller});

  final ChatController controller;

  @override
  State<LobbyScreen> createState() => _LobbyScreenState();
}

class _LobbyScreenState extends State<LobbyScreen> {
  ChatController get _chat => widget.controller;

  // Ad hatasıyla girişe dönülürken ikinci kez pop yapılmasın.
  bool _leaving = false;

  @override
  void initState() {
    super.initState();
    _chat.addListener(_onChatChanged);

    // Ad hatası bu ekran açılmadan önce gelmiş olabilir (sunucu join'e hemen
    // cevap verir), o yüzden ilk karede mevcut durumu da kontrol ediyoruz.
    WidgetsBinding.instance.addPostFrameCallback((_) => _onChatChanged());
  }

  void _onChatChanged() {
    final error = _chat.lastError;
    if (error == null || !mounted || _leaving) return;
    if (ModalRoute.of(context)?.isCurrent != true) return;

    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(errorText(error))));

    if (isNameError(error)) {
      // Sunucu bağlantıyı kapattı; girişe dön (bu ekran kapanınca bağlantı da kapanır).
      _leaving = true;
      Navigator.of(context).pop();
    } else {
      // Dinleyici içinden tekrar bildirim göndermemek için sonraya bırakılır.
      scheduleMicrotask(() {
        if (mounted) _chat.clearError();
      });
    }
  }

  void _openRoom() {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => RoomScreen(controller: _chat)),
    );
  }

  void _openDm(String peer) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => DmScreen(controller: _chat, peer: peer),
      ),
    );
  }

  @override
  void dispose() {
    _chat.removeListener(_onChatChanged);
    _chat.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _chat,
      builder: (context, _) {
        final online = _chat.users;

        // Ayrılmış olsalar bile sohbet geçmişi olan kişiler listede kalır.
        final people = <String>{...online, ..._chat.dmPeers}.toList()..sort();

        return Scaffold(
          appBar: AppBar(title: Text('Lobi - ${_chat.me ?? ''}')),
          body: ListView(
            children: [
              Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  _chat.isConnected
                      ? 'Bağlı · ${online.length} kişi daha çevrimiçi'
                      : 'Bağlantı yok',
                ),
              ),

              // Grup sohbeti: artık otomatik açılmıyor, buradan seçiliyor.
              ListTile(
                leading: const CircleAvatar(child: Icon(Icons.groups)),
                title: const Text('Oda'),
                subtitle: const Text('Herkesin gördüğü grup sohbeti'),
                trailing: _chat.roomUnread > 0
                    ? Badge(label: Text('${_chat.roomUnread}'))
                    : const Icon(Icons.chevron_right),
                onTap: _openRoom,
              ),

              const Divider(height: 1),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                child: Text(
                  'ÖZEL MESAJ',
                  style: Theme.of(context).textTheme.labelMedium,
                ),
              ),

              if (people.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 16),
                  child: Text('Odada başka kimse yok.'),
                ),

              for (final peer in people)
                ListTile(
                  leading: CircleAvatar(
                    child: Text(peer.characters.first.toUpperCase()),
                  ),
                  title: Text(peer),
                  subtitle: Text(
                    online.contains(peer) ? 'Çevrimiçi' : 'Çevrimiçi değil',
                  ),
                  trailing: _chat.unreadCount(peer) > 0
                      ? Badge(label: Text('${_chat.unreadCount(peer)}'))
                      : const Icon(Icons.chevron_right),
                  onTap: () => _openDm(peer),
                ),
            ],
          ),
        );
      },
    );
  }
}
