import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:upi_mesh_app/core/theme/app_theme.dart';

void main() {
  testWidgets('App theme builds a valid Material app shell', (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: const Scaffold(body: Center(child: Text('UPI Offline Mesh'))),
      ),
    );

    expect(find.text('UPI Offline Mesh'), findsOneWidget);
  });
}