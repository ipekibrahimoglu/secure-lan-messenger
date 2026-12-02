import 'package:flutter/material.dart';

import 'network/fake_connection.dart';
import 'protocol/chat_connection.dart';
import 'screens/login_screen.dart';

void main() {
  runApp(const MyApp());
}

/// Uygulamanın kullandığı bağlantıyı üretir.
///
/// Şimdilik sahte bağlantı: sunucu olmadan "ayşe" ve "mehmet" çevrimiçi görünür,
/// onlara gönderilen özel mesaj geri gelir. Sunucu katmanı hazır olunca burada
/// `ChatClient()` (lib/network/ws_client.dart) döndürülür.
ChatConnection createConnection() => FakeConnection();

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
      // startServer: sunucu katmanı hazır olunca ChatHost'u başlatan fonksiyon verilir.
      home: const LoginScreen(createConnection: createConnection),
    );
  }
}
