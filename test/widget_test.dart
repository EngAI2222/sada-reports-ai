// Basic smoke test for Sada Reports AI.
//
// Verifies that the app builds without throwing exceptions.
// This is a placeholder test — expand it as the app grows.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:voice_report_app/main.dart';

void main() {
  testWidgets('App builds without crashing', (WidgetTester tester) async {
    await tester.pumpWidget(const SadaReportsApp());
    // Basic check: MaterialApp exists
    expect(find.byType(MaterialApp), findsOneWidget);
  });
}
