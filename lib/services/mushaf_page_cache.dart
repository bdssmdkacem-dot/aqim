import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:http/http.dart' as http;

/// Downloads a single official Mushaf page on first use and keeps it on-device.
///
/// Artwork URLs are pinned to an immutable Quran.ws release. The cache is
/// separated by riwaya so Hafs and Warsh can never overwrite one another.
class MushafPageCache {
  MushafPageCache._();

  static final MushafPageCache instance = MushafPageCache._();

  static const String _release = 'v1.1.1';
  static const String _cdn = 'https://cdn.quran.ws/svg/pages/$_release';
  static const Duration _timeout = Duration(seconds: 25);

  final Map<String, Future<File>> _inFlight = <String, Future<File>>{};

  String _edition(String riwaya) {
    switch (riwaya) {
      case 'hafs':
        return 'hafs-kfqc';
      case 'warsh':
        return 'warsh-kfqc';
      default:
        throw ArgumentError.value(riwaya, 'riwaya');
    }
  }

  Future<Directory> _cacheDirectory(String riwaya) async {
    final root = await getApplicationSupportDirectory();
    final directory = Directory(
      '${root.path}${Platform.pathSeparator}quran_mushaf${Platform.pathSeparator}${_edition(riwaya)}',
    );
    if (!await directory.exists()) {
      await directory.create(recursive: true);
    }
    return directory;
  }

  Future<File> pageFile(String riwaya, int page) async {
    if (page < 1 || page > 604) {
      throw ArgumentError.value(page, 'page', 'Must be between 1 and 604.');
    }
    final edition = _edition(riwaya);
    final key = '$edition:$page';
    final existing = _inFlight[key];
    if (existing != null) return existing;

    final future = _resolvePage(riwaya, page);
    _inFlight[key] = future;
    try {
      return await future;
    } finally {
      _inFlight.remove(key);
    }
  }

  Future<File> _resolvePage(String riwaya, int page) async {
    final directory = await _cacheDirectory(riwaya);
    final name = page.toString().padLeft(3, '0');
    final target = File(
      '${directory.path}${Platform.pathSeparator}$name.svg',
    );
    if (await target.exists() && await target.length() > 100) {
      return target;
    }

    final edition = _edition(riwaya);
    final artworkUri = Uri.parse('$_cdn/$edition/$name.svg');
    final response = await http.get(artworkUri).timeout(_timeout);
    if (response.statusCode != HttpStatus.ok) {
      throw HttpException(
        'تعذر تنزيل صفحة المصحف (HTTP ${response.statusCode}).',
        uri: artworkUri,
      );
    }

    var svg = utf8.decode(response.bodyBytes, allowMalformed: false);
    if (!svg.contains('<svg') || !svg.contains('</svg>')) {
      throw const FormatException('Invalid Mushaf SVG page.');
    }

    // The first two pages are an opening spread. Crop them to the actual
    // ayah artwork bounds instead of scaling a mostly-empty spread canvas.
    if (page <= 2) {
      final metadataUri = Uri.parse('$_cdn/$edition/$name.json');
      final metadata = await http.get(metadataUri).timeout(_timeout);
      if (metadata.statusCode != HttpStatus.ok) {
        throw HttpException(
          'تعذر تنزيل بيانات صفحة المصحف.',
          uri: metadataUri,
        );
      }
      final decoded = jsonDecode(utf8.decode(metadata.bodyBytes));
      if (decoded is! List || decoded.isEmpty) {
        throw const FormatException('Invalid opening-page metadata.');
      }
      final bounds = _openingPageBounds(decoded);
      svg = _cropViewBox(svg, bounds);
    }

    final temporary = File('${target.path}.part');
    await temporary.writeAsString(svg, flush: true);
    if (await target.exists()) await target.delete();
    await temporary.rename(target.path);
    return target;
  }

  _Bounds _openingPageBounds(List<dynamic> ayahs) {
    var minX = double.infinity;
    var minY = double.infinity;
    var maxX = double.negativeInfinity;
    var maxY = double.negativeInfinity;

    for (final raw in ayahs) {
      if (raw is! Map<String, dynamic>) continue;
      final polygon = raw['polygon'];
      if (polygon is! String) continue;
      final values = RegExp(r'-?\d+(?:\.\d+)?')
          .allMatches(polygon)
          .map((match) => double.parse(match.group(0)!))
          .toList(growable: false);
      for (var i = 0; i + 1 < values.length; i += 2) {
        minX = math.min(minX, values[i]);
        maxX = math.max(maxX, values[i]);
        minY = math.min(minY, values[i + 1]);
        maxY = math.max(maxY, values[i + 1]);
      }
    }

    if (!minX.isFinite || !minY.isFinite ||
        !maxX.isFinite || !maxY.isFinite ||
        maxX <= minX || maxY <= minY) {
      throw const FormatException('Opening-page bounds are missing.');
    }

    const margin = 22.0;
    return _Bounds(
      minX - margin,
      minY - margin,
      maxX - minX + margin * 2,
      maxY - minY + margin * 2,
    );
  }

  String _cropViewBox(String svg, _Bounds bounds) {
    final viewBox = RegExp(r'viewBox\s*=\s*["\x27][^"\x27]+["\x27]');
    if (!viewBox.hasMatch(svg)) {
      throw const FormatException('Mushaf SVG has no viewBox.');
    }
    return svg.replaceFirst(
      viewBox,
      'viewBox="${bounds.x} ${bounds.y} ${bounds.width} ${bounds.height}"',
    );
  }

  /// Removes only corrupt/incomplete cached pages; successful pages stay
  /// available offline until the user clears app data or uninstalls the app.
  Future<void> removeCorruptPage(String riwaya, int page) async {
    final directory = await _cacheDirectory(riwaya);
    final name = page.toString().padLeft(3, '0');
    final file = File(
      '${directory.path}${Platform.pathSeparator}$name.svg',
    );
    if (await file.exists()) await file.delete();
  }

  @visibleForTesting
  Future<void> clearMemoryRequests() async {
    _inFlight.clear();
  }
}

class _Bounds {
  const _Bounds(this.x, this.y, this.width, this.height);

  final double x;
  final double y;
  final double width;
  final double height;
}
