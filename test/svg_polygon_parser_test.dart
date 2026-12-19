import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:aqim/utils/svg_polygon_parser.dart';

void main() {
  group('SvgPolygonParser', () {
    test('parses the opening-page bare points list', () {
      final path = SvgPolygonParser.parse(
        '181.08,18.31 57.54,18.31 57.54,48.94 181.08,48.94',
      );

      expect(path, isNotNull);
      expect(path!.contains(const Offset(100, 30)), isTrue);
      expect(path.contains(const Offset(20, 30)), isFalse);
    });

    test('keeps separate SVG subpaths disconnected', () {
      final path = SvgPolygonParser.parse(
        'M 0 0 L 10 0 L 10 10 L 0 10 Z '
        'M 20 0 L 30 0 L 30 10 L 20 10 Z',
      );

      expect(path, isNotNull);
      expect(path!.contains(const Offset(5, 5)), isTrue);
      expect(path.contains(const Offset(25, 5)), isTrue);
      expect(path.contains(const Offset(15, 5)), isFalse);
    });

    test('supports relative line commands and horizontal/vertical segments', () {
      final path = SvgPolygonParser.parse('m 0 0 h 10 v 10 h -10 z');

      expect(path, isNotNull);
      expect(path!.contains(const Offset(5, 5)), isTrue);
      expect(path.contains(const Offset(15, 5)), isFalse);
    });

    test('rejects unsupported path commands instead of guessing', () {
      expect(SvgPolygonParser.parse('M 0 0 C 1 1 2 2 3 3 Z'), isNull);
    });
  });
}
