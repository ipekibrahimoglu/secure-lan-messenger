import 'package:flutter_test/flutter_test.dart';

import 'package:flutter_application_1/main.dart';

void main() {
  testWidgets('Giriş ekranı açılır', (WidgetTester tester) async {
    await tester.pumpWidget(const MyApp());

    expect(find.text('Şifreli Mesajlaşma - Giriş'), findsOneWidget);
    expect(find.text('Sohbete Katıl'), findsOneWidget);
  });

  testWidgets('Boş alanlarla giriş yapılmaz', (WidgetTester tester) async {
    await tester.pumpWidget(const MyApp());

    // Parola alanı varsayılan olarak dolu; kullanıcı adını boş bırakıyoruz.
    await tester.tap(find.text('Sohbete Katıl'));
    await tester.pump();

    expect(find.text('Lütfen tüm alanları doldurun!'), findsOneWidget);
    expect(find.text('Şifreli Mesajlaşma - Giriş'), findsOneWidget);
  });
}
