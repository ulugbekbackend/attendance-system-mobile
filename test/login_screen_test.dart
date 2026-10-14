import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:attendance/features/auth/login_screen.dart';

void main() {
  testWidgets('login: bo\'sh maydonlar tekshiriladi', (tester) async {
    await tester.pumpWidget(const ProviderScope(child: MaterialApp(home: LoginScreen())));

    await tester.enterText(find.byType(TextFormField).first, '90123');
    await tester.tap(find.text('Kirish'));
    await tester.pump();

    expect(find.text('9 ta raqam kiriting (masalan 901234567)'), findsOneWidget);
    expect(find.text('Parolni kiriting'), findsOneWidget);
  });

  testWidgets('login: telefon maydoniga faqat 9 ta raqam', (tester) async {
    await tester.pumpWidget(const ProviderScope(child: MaterialApp(home: LoginScreen())));

    await tester.enterText(find.byType(TextFormField).first, '+99890abc1234567890');
    await tester.pump();

    final field = tester.widget<EditableText>(find.byType(EditableText).first);
    expect(field.controller.text, '998901234');
  });
}
