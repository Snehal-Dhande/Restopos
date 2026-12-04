import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:restopos/main.dart';
import 'package:restopos/features/auth/screens/login_screen.dart';

void main() {
  testWidgets('RestoPOS app loads successfully', (WidgetTester tester) async {
    await tester.pumpWidget(const RestoPOSApp());

    // Verify that the application starts.
    expect(find.byType(MaterialApp), findsOneWidget);

    // Verify that the login screen is displayed.
    expect(find.byType(LoginScreen), findsOneWidget);

    // Verify that the screen contains a Scaffold.
    expect(find.byType(Scaffold), findsWidgets);
  });
}
