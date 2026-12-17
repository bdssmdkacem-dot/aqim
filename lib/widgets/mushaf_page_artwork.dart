import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../services/mushaf_page_cache.dart';
import '../utils/svg_polygon_parser.dart';

/// Full printed page with the upstream ayah hit-regions kept in the same
/// coordinate system as the SVG artwork.
class MushafPageArtwork extends StatefulWidget {
  const MushafPageArtwork({
    super.key,
    required this.riwaya,
    required this.page,
    this.onAyahTap,
    this.onAyahLongPress,
    this.onEmptyTap,
    this.offlineFallback,
  });

  final String riwaya;
  final int page;
  final void Function(int surah, int ayah)? onAyahTap;
  final void Function(int surah, int ayah)? onAyahLongPress;
  final VoidCallback? onEmptyTap;
  final Widget Function()? offlineFallback;

  @override
  State<MushafPageArtwork> createState() => _MushafPageArtworkState();
}

class _MushafPageArtworkState extends State<MushafPageArtwork> {
  late Future<MushafPageFiles> _future;
  (int, int)? _pressedAyah;
  static final Map<String, Future<Rect>> _openingPageBounds = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant MushafPageArtwork oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.riwaya != widget.riwaya ||
        oldWidget.page != widget.page) {
      _load();
    }
  }

  void _load() {
    _future = MushafPageCache.instance.loadPage(widget.riwaya, widget.page);
  }

  void _retry() => setState(_load);

  Future<void> _redownload() async {
    await MushafPageCache.instance.removePage(widget.riwaya, widget.page);
    if (mounted) setState(_load);
  }

  Widget _errorView() {
    final fallback = widget.offlineFallback?.call();
    if (fallback == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.cloud_off_rounded,
                  color: Color(0xFF9B6B36), size: 38),
              const SizedBox(height: 12),
              const Text(
                'تعذر تحميل صفحة المصحف. يمكنك إعادة المحاولة عند توفر الاتصال.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Color(0xFF604A32), height: 1.7),
              ),
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: _redownload,
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('إعادة المحاولة'),
              ),
            ],
          ),
        ),
      );
    }

    return Stack(
      fit: StackFit.expand,
      children: [
        fallback,
        Positioned(
          top: 6,
          left: 8,
          right: 8,
          child: Material(
            color: Colors.black.withOpacity(.72),
            borderRadius: BorderRadius.circular(10),
            child: Row(
              children: [
                const Expanded(
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    child: Text(
                      'تعذر تحميل صورة الصفحة؛ يمكنك القراءة بالنص دون إنترنت.',
                      textAlign: TextAlign.right,
                      style: TextStyle(color: Colors.white, fontSize: 10),
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'إعادة تحميل صفحة المصحف',
                  onPressed: _redownload,
                  icon: const Icon(Icons.refresh_rounded,
                      color: Color(0xFFE0B85C), size: 20),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  List<_AyahRegion> _regions(dynamic decoded) {
    if (decoded is! List) return const [];
    return decoded.whereType<Map<String, dynamic>>().map((entry) {
      final polygon = entry['polygon'];
      final surah = entry['surahNumber'];
      final ayah = entry['ayahNumber'];
      if (polygon is! String || surah is! int || ayah is! int) return null;
      final path = SvgPolygonParser.parse(polygon);
      if (path == null) return null;
      return _AyahRegion(surah, ayah, path);
    }).whereType<_AyahRegion>().toList(growable: false);
  }

  Rect? _viewBox(String svg) {
    final match = RegExp(
      r'viewBox\s*=\s*["\x27]\s*(-?[\d.]+)[ ,]+(-?[\d.]+)[ ,]+([\d.]+)[ ,]+([\d.]+)',
    ).firstMatch(svg);
    if (match == null) return null;
    final x = double.tryParse(match.group(1)!);
    final y = double.tryParse(match.group(2)!);
    final width = double.tryParse(match.group(3)!);
    final height = double.tryParse(match.group(4)!);
    if (x == null || y == null || width == null || height == null ||
        width <= 0 || height <= 0) return null;
    return Rect.fromLTWH(x, y, width, height);
  }

  Future<Rect> _displayViewBox(String svg, Rect declared) {
    if (widget.page > 2) return Future.value(declared);
    final key = '${widget.riwaya}:${widget.page}';
    return _openingPageBounds.putIfAbsent(
      key,
      () => _measureInkBounds(svg, declared),
    );
  }

  Future<Rect> _measureInkBounds(String svg, Rect declared) async {
    ui.Picture? picture;
    ui.Image? image;
    try {
      final info = await vg.loadPicture(SvgStringLoader(svg), null);
      picture = info.picture;
      final width = info.size.width.round().clamp(1, 2048).toInt();
      final height = info.size.height.round().clamp(1, 2048).toInt();
      image = await picture.toImage(width, height);
      final bytes = await image.toByteData(
        format: ui.ImageByteFormat.rawRgba,
      );
      if (bytes == null) return declared;

      var minX = width;
      var minY = height;
      var maxX = -1;
      var maxY = -1;
      final data = bytes.buffer.asUint8List(
        bytes.offsetInBytes,
        bytes.lengthInBytes,
      );
      for (var y = 0; y < height; y++) {
        for (var x = 0; x < width; x++) {
          final alpha = data[(y * width + x) * 4 + 3];
          if (alpha > 8) {
            if (x < minX) minX = x;
            if (x > maxX) maxX = x;
            if (y < minY) minY = y;
            if (y > maxY) maxY = y;
          }
        }
      }
      if (maxX < minX || maxY < minY) return declared;

      final scaleX = declared.width / width;
      final scaleY = declared.height / height;
      final ink = Rect.fromLTRB(
        declared.left + minX * scaleX,
        declared.top + minY * scaleY,
        declared.left + (maxX + 1) * scaleX,
        declared.top + (maxY + 1) * scaleY,
      );
      final padding = math.max(ink.width, ink.height) * 0.04;
      return ink.inflate(padding);
    } catch (error) {
      debugPrint('Mushaf opening-page ink bounds failed: $error');
      return declared;
    } finally {
      image?.dispose();
      picture?.dispose();
    }
  }

  String _svgWithViewBox(String svg, Rect viewBox) {
    final value = [
      viewBox.left,
      viewBox.top,
      viewBox.width,
      viewBox.height,
    ].map((number) => number.toStringAsFixed(4)).join(' ');
    return svg.replaceFirst(
      RegExp(r'viewBox\s*=\s*["\x27][^"\x27]+["\x27]'),
      'viewBox="$value"',
    );
  }

  (int, int)? _hit(
    Offset point,
    Size size,
    Rect viewBox,
    List<_AyahRegion> regions,
  ) {
    final scale = math.min(
      size.width / viewBox.width,
      size.height / viewBox.height,
    );
    final drawnWidth = viewBox.width * scale;
    final drawnHeight = viewBox.height * scale;
    final left = (size.width - drawnWidth) / 2;
    final top = (size.height - drawnHeight) / 2;
    final x = (point.dx - left) / scale + viewBox.left;
    final y = (point.dy - top) / scale + viewBox.top;
    final sourcePoint = Offset(x, y);
    for (final region in regions.reversed) {
      if (region.path.contains(sourcePoint)) {
        return (region.surah, region.ayah);
      }
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<MushafPageFiles>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.hasError) return _errorView();

        final files = snapshot.data;
        if (files == null) {
          return const Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircularProgressIndicator(color: Color(0xFF9B783E)),
                SizedBox(height: 14),
                Text(
                  'جارٍ تنزيل الصفحة وحفظها للقراءة دون إنترنت…',
                  style: TextStyle(color: Color(0xFF604A32), fontSize: 12),
                ),
              ],
            ),
          );
        }

        return FutureBuilder<String>(
          future: files.svg.readAsString(),
          builder: (context, svgSnapshot) {
            if (!svgSnapshot.hasData) {
              if (svgSnapshot.hasError) return _errorView();
              return const Center(
                child: CircularProgressIndicator(color: Color(0xFF9B783E)),
              );
            }

            final svg = svgSnapshot.data!;
            final viewBox = _viewBox(svg);
            if (viewBox == null) return _errorView();

            return FutureBuilder<String>(
              future: files.metadata.readAsString(),
              builder: (context, metadataSnapshot) {
                if (metadataSnapshot.hasError) return _errorView();
                if (!metadataSnapshot.hasData) {
                  return const Center(
                    child: CircularProgressIndicator(color: Color(0xFF9B783E)),
                  );
                }
                List<_AyahRegion> regions;
                try {
                  regions = _regions(jsonDecode(metadataSnapshot.data!));
                } catch (error) {
                  debugPrint('Mushaf ayah metadata parse failed: $error');
                  return _errorView();
                }
                if (regions.isEmpty) return _errorView();
                return FutureBuilder<Rect>(
                  future: _displayViewBox(svg, viewBox),
                  builder: (context, boundsSnapshot) {
                    final displayViewBox = boundsSnapshot.data;
                    if (boundsSnapshot.hasError) return _errorView();
                    if (displayViewBox == null) {
                      return const Center(
                        child: CircularProgressIndicator(
                          color: Color(0xFF9B783E),
                        ),
                      );
                    }
                    final displaySvg = _svgWithViewBox(svg, displayViewBox);
                    return LayoutBuilder(
                      builder: (context, constraints) {
                        final size = Size(
                          constraints.maxWidth,
                          constraints.maxHeight,
                        );
                        return GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTapDown: (details) {
                            _pressedAyah = _hit(
                              details.localPosition,
                              size,
                              displayViewBox,
                              regions,
                            );
                          },
                          onTap: () {
                            final hit = _pressedAyah;
                            _pressedAyah = null;
                            if (hit == null) {
                              widget.onEmptyTap?.call();
                            } else {
                              widget.onAyahTap?.call(hit.$1, hit.$2);
                            }
                          },
                          onLongPress: () {
                            final hit = _pressedAyah;
                            if (hit != null) {
                              widget.onAyahLongPress?.call(hit.$1, hit.$2);
                            }
                          },
                          child: SvgPicture.string(
                            displaySvg,
                            width: size.width,
                            height: size.height,
                            fit: BoxFit.contain,
                            alignment: Alignment.center,
                            placeholderBuilder: (_) => const Center(
                              child: CircularProgressIndicator(
                                color: Color(0xFF9B783E),
                              ),
                            ),
                            errorBuilder: (context, error, stackTrace) {
                              debugPrint('Mushaf SVG render failed: $error');
                              return _errorView();
                            },
                          ),
                        );
                      },
                    );
                  },
                );
              },
            );
          },
        );
      },
    );
  }
}

class _AyahRegion {
  const _AyahRegion(this.surah, this.ayah, this.path);
  final int surah;
  final int ayah;
  final Path path;
}
