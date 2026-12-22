import 'package:aqim/screens/quran_sources_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('shows the verified Hafs, Warsh and Mushaf source credits',
      (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: QuranSourcesScreen()),
    );

    expect(find.text('Tanzil Project — نص حفص العثماني'), findsOneWidget);
    expect(find.text('Quranpedia — نص رواية ورش'), findsOneWidget);
    expect(find.text('Quran.ws — صفحات المصحف ومواضع الآيات'), findsOneWidget);
    expect(find.text('مجمع الملك فهد لطباعة المصحف الشريف'), findsOneWidget);
    expect(find.textContaining('2026-12-22'), findsOneWidget);
  });
}
