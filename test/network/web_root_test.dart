import 'dart:convert';
import 'dart:io';

import 'package:flutter_application_1/network/ws_server.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('web derlemesi yoksa 404 ile birlikte açıklama döner', () async {
    final server = ChatServer();
    await server.start(
      port: 0,
      address: InternetAddress.loopbackIPv4,
      webRoot: 'olmayan_klasor/build/web',
    );
    addTearDown(server.close);

    final client = HttpClient();
    addTearDown(client.close);
    final request = await client.get('127.0.0.1', server.boundPort!, '/');
    final response = await request.close();
    final body = await response.transform(utf8.decoder).join();

    expect(response.statusCode, HttpStatus.notFound);
    expect(body, contains('flutter build web'));
  });
}
