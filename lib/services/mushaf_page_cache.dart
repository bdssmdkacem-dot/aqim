import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

/// On-demand, immutable-version cache for the printed Hafs and Warsh pages.
/// Artwork and ayah hit-region metadata are stored together per riwaya/page.
class MushafPageCache {
  MushafPageCache._({
    http.Client? client,
    Future<Directory> Function()? supportDirectoryProvider,
  })  : _client = client ?? http.Client(),
        _supportDirectoryProvider =
            supportDirectoryProvider ?? getApplicationSupportDirectory;

  @visibleForTesting
  MushafPageCache.forTesting({
    required http.Client client,
    required Future<Directory> Function() supportDirectoryProvider,
  }) : this._(
          client: client,
          supportDirectoryProvider: supportDirectoryProvider,
        );

  static final MushafPageCache instance = MushafPageCache._();

  final http.Client _client;
  final Future<Directory> Function() _supportDirectoryProvider;

  static const String release = 'v1.1.1';
  static const String _cdn = 'https://cdn.quran.ws/svg/pages/$release';
  static const Duration _timeout = Duration(seconds: 25);

  final Map<String, Future<MushafPageFiles>> _inFlight = {};

  String editionFor(String riwaya) {
    switch (riwaya) {
      case 'hafs':
        return 'hafs-kfqc';
      case 'warsh':
        return 'warsh-kfqc';
      default:
        throw ArgumentError.value(riwaya, 'riwaya');
    }
  }

  Future<Directory> _directory(String riwaya) async {
    final root = await _supportDirectoryProvider();
    final directory = Directory(
      '${root.path}${Platform.pathSeparator}quran_mushaf'
      '${Platform.pathSeparator}${editionFor(riwaya)}',
    );
    if (!await directory.exists()) {
      await directory.create(recursive: true);
    }
    return directory;
  }

  Future<MushafPageFiles> loadPage(String riwaya, int page) async {
    if (page < 1 || page > 604) {
      throw ArgumentError.value(page, 'page', 'Expected page 1–604.');
    }
    final key = '${editionFor(riwaya)}:$page';
    final pending = _inFlight[key];
    if (pending != null) return pending;

    final future = _resolve(riwaya, page);
    _inFlight[key] = future;
    try {
      return await future;
    } finally {
      _inFlight.remove(key);
    }
  }

  Future<MushafPageFiles> _resolve(String riwaya, int page) async {
    final directory = await _directory(riwaya);
    final stem = page.toString().padLeft(3, '0');
    final svgFile = File('${directory.path}${Platform.pathSeparator}$stem.svg');
    final jsonFile = File('${directory.path}${Platform.pathSeparator}$stem.json');

    if (await _hasValidCachedPair(svgFile, jsonFile)) {
      return MushafPageFiles(svg: svgFile, metadata: jsonFile);
    }

    final edition = editionFor(riwaya);
    final base = Uri.parse('$_cdn/$edition/$stem');
    final responses = await Future.wait([
      _client.get(base.replace(path: '${base.path}.svg')).timeout(_timeout),
      _client.get(base.replace(path: '${base.path}.json')).timeout(_timeout),
    ]);
    if (responses[0].statusCode != HttpStatus.ok ||
        responses[1].statusCode != HttpStatus.ok) {
      throw HttpException(
        'تعذر تنزيل الصفحة وبيانات مواضع الآيات.',
        uri: base,
      );
    }

    final svg = utf8.decode(responses[0].bodyBytes, allowMalformed: false);
    if (!svg.contains('<svg') || !svg.contains('</svg>') ||
        !svg.contains('viewBox')) {
      throw const FormatException('Invalid Mushaf SVG page.');
    }
    final metadata = _parseMetadata(utf8.decode(responses[1].bodyBytes));

    // Keep the original artwork and its original viewBox untouched. In
    // particular, never crop to ayah polygons: that would cut off the
    // printed surah heading, ornaments, page frame, and page number.
    final svgPart = File('${svgFile.path}.part');
    final jsonPart = File('${jsonFile.path}.part');
    try {
      await svgPart.writeAsString(svg, flush: true);
      await jsonPart.writeAsString(jsonEncode(metadata), flush: true);
      if (await svgFile.exists()) await svgFile.delete();
      if (await jsonFile.exists()) await jsonFile.delete();
      await svgPart.rename(svgFile.path);
      await jsonPart.rename(jsonFile.path);
      return MushafPageFiles(svg: svgFile, metadata: jsonFile);
    } catch (_) {
      // A failed pair commit must not leave temporary files that could be
      // mistaken for a completed page on a later retry.
      if (await svgPart.exists()) await svgPart.delete();
      if (await jsonPart.exists()) await jsonPart.delete();
      rethrow;
    }
  }

  Future<bool> _hasValidCachedPair(File svgFile, File jsonFile) async {
    if (!await svgFile.exists() || !await jsonFile.exists()) return false;
    try {
      final svg = await svgFile.readAsString();
      if (!_isValidSvg(svg)) return false;
      _parseMetadata(await jsonFile.readAsString());
      return true;
    } catch (_) {
      return false;
    }
  }

  bool _isValidSvg(String svg) =>
      svg.contains('<svg') && svg.contains('</svg>') && svg.contains('viewBox');

  List<dynamic> _parseMetadata(String source) {
    final decoded = jsonDecode(source);
    if (decoded is! List || decoded.isEmpty) {
      throw const FormatException('Invalid Mushaf ayah metadata.');
    }
    for (final entry in decoded) {
      if (entry is! Map ||
          entry['polygon'] is! String ||
          (entry['polygon'] as String).trim().isEmpty ||
          entry['surahNumber'] is! int ||
          entry['ayahNumber'] is! int ||
          (entry['surahNumber'] as int) < 1 ||
          (entry['surahNumber'] as int) > 114 ||
          (entry['ayahNumber'] as int) < 1) {
        throw const FormatException('Invalid Mushaf ayah metadata entry.');
      }
    }
    return List<dynamic>.from(decoded);
  }

  Future<void> removePage(String riwaya, int page) async {
    final directory = await _directory(riwaya);
    final stem = page.toString().padLeft(3, '0');
    for (final extension in ['svg', 'json']) {
      final file = File(
        '${directory.path}${Platform.pathSeparator}$stem.$extension',
      );
      if (await file.exists()) await file.delete();
    }
  }

  @visibleForTesting
  void clearPendingForTest() => _inFlight.clear();
}

class MushafPageFiles {
  const MushafPageFiles({required this.svg, required this.metadata});
  final File svg;
  final File metadata;
}
