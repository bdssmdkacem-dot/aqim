import 'dart:math' as math;
import 'dart:ui';

/// Parses the two polygon encodings used by Quran.ws:
/// - pages 1–2: a whitespace/comma separated list of x,y points;
/// - pages 3–604: SVG path data, commonly containing multiple M/L/Z subpaths.
///
/// Subpaths must remain separate. Joining them creates false hit regions
/// between the printed line strips of one ayah.
class SvgPolygonParser {
  SvgPolygonParser._();

  static final RegExp _tokenPattern = RegExp(
    r'([MmLlHhVvZz])|([-+]?(?:\\d*\\.)?\\d+(?:[eE][-+]?\\d+)?)',
  );
  static final RegExp _numberPattern = RegExp(
    r'[-+]?(?:\\d*\\.)?\\d+(?:[eE][-+]?\\d+)?',
  );

  static Path? parse(String source) {
    final value = source.trim();
    if (value.isEmpty) return null;
    if (!RegExp(r'[A-Za-z]').hasMatch(value)) {
      return _parsePointList(value);
    }
    return _parsePathData(value);
  }

  static Path? _parsePointList(String source) {
    final values = _numberPattern
        .allMatches(source)
        .map((match) => double.tryParse(match.group(0)!))
        .toList(growable: false);
    if (values.length < 6 || values.length.isOdd ||
        values.any((value) => value == null || !value.isFinite)) {
      return null;
    }
    final path = Path()..moveTo(values[0]!, values[1]!);
    for (var i = 2; i < values.length; i += 2) {
      path.lineTo(values[i]!, values[i + 1]!);
    }
    path.close();
    return path;
  }

  static Path? _parsePathData(String source) {
    final matches = _tokenPattern.allMatches(source).toList(growable: false);
    if (matches.isEmpty) return null;

    // Reject unknown SVG commands instead of silently producing wrong hit areas.
    final remainder = source.replaceAll(_tokenPattern, '').replaceAll(
      RegExp(r'[\\s,]+'),
      '',
    );
    if (remainder.isNotEmpty) return null;

    final tokens = matches
        .map((match) => match.group(1) ?? match.group(2)!)
        .toList(growable: false);
    final path = Path();
    var index = 0;
    String? command;
    var x = 0.0;
    var y = 0.0;
    var startX = 0.0;
    var startY = 0.0;
    var hasSubpath = false;

    double? number() {
      if (index >= tokens.length ||
          RegExp(r'^[A-Za-z]$').hasMatch(tokens[index])) {
        return null;
      }
      return double.tryParse(tokens[index++]);
    }

    while (index < tokens.length) {
      if (RegExp(r'^[A-Za-z]$').hasMatch(tokens[index])) {
        command = tokens[index++];
        if (command == 'Z' || command == 'z') {
          if (!hasSubpath) return null;
          path.close();
          x = startX;
          y = startY;
          command = null;
          continue;
        }
      }
      if (command == null) return null;

      final relative = command == command.toLowerCase();
      switch (command.toUpperCase()) {
        case 'M':
        case 'L':
          final px = number();
          final py = number();
          if (px == null || py == null ||
              !px.isFinite || !py.isFinite) return null;
          final nextX = relative ? x + px : px;
          final nextY = relative ? y + py : py;
          if (command.toUpperCase() == 'M' && !hasSubpath) {
            path.moveTo(nextX, nextY);
            startX = nextX;
            startY = nextY;
            hasSubpath = true;
            // Additional coordinate pairs after M are implicit L commands.
            command = relative ? 'l' : 'L';
          } else if (command.toUpperCase() == 'M') {
            path.moveTo(nextX, nextY);
            startX = nextX;
            startY = nextY;
            hasSubpath = true;
            command = relative ? 'l' : 'L';
          } else {
            if (!hasSubpath) return null;
            path.lineTo(nextX, nextY);
          }
          x = nextX;
          y = nextY;
          break;
        case 'H':
          final px = number();
          if (px == null || !px.isFinite || !hasSubpath) return null;
          x = relative ? x + px : px;
          path.lineTo(x, y);
          break;
        case 'V':
          final py = number();
          if (py == null || !py.isFinite || !hasSubpath) return null;
          y = relative ? y + py : py;
          path.lineTo(x, y);
          break;
        default:
          return null;
      }
    }

    return hasSubpath ? path : null;
  }
}
