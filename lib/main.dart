import 'package:flutter/material.dart';

import 'network/chat_host.dart';
import 'network/ws_client.dart';
import 'protocol/chat_connection.dart';
import 'screens/login_screen.dart';

void main() {
  runApp(const MyApp());
}

/// Uygulamanın kullandığı bağlantıyı üretir: gerçek WebSocket istemcisi.
ChatConnection createConnection() => WsChatConnection();

/// "Sunucu ol" seçilince bu cihazda sohbet sunucusunu başlatır.
final ChatServer _server = ChatServer();

Future<void> startServer() async {
  // webRoot verilince sunucu, /ws dışındaki isteklere build/web klasöründeki
  // web derlemesini sunar; böylece aynı ağdaki cihazlar tarayıcıdan katılabilir.
  if (!_server.isRunning) await _server.start(webRoot: 'build/web');
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Şifreli Mesajlaşma',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.deepPurple),
        useMaterial3: true,
      ),
      home: const LoginScreen(
        createConnection: createConnection,
        startServer: startServer,
      ),
    );
  }
}
