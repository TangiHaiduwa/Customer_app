import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:handl_2/main.dart';

void main() {
  testWidgets('App launches and shows welcome screen', (WidgetTester tester) async {
    // Build our app and trigger a frame.
    await tester.pumpWidget(const HandlApp());

    // Verify that the welcome screen is shown
    expect(find.text('Handl'), findsOneWidget);
    expect(find.text('Trusted local services'), findsOneWidget);
    expect(find.text('Get Started'), findsOneWidget);
    expect(find.text('Sign In'), findsOneWidget);
  });
}