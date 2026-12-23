import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../services/mushaf_page_cache.dart';
import '../theme/app_theme.dart';
import '../utils/mushaf_view_box_fitter.dart';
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
  Future<Rect>? _displayViewBoxFuture;
  (int, int)? _pressedAyah;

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
    _displayViewBoxFuture = null;
    _future = MushafPageCache.instance.loadPage(widget.riwaya, widget.page);
  }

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

  Future<Rect> _displayViewBox(String svg, Rect declared) async {
    // Only the two opening pages use a small region of the declared spread
    // viewBox. Fit the complete painted artwork (including ornaments/frame),
    // not just the ayah polygons, so decoration and hit regions stay aligned.
    if (widget.page > 2) return declared;

    try {
      final pictureInfo = await vg.loadPicture(SvgStringLoader(svg), null);
      try {
        final sourceSize = pictureInfo.size;
        if (sourceSize.isEmpty ||
            (sourceSize.aspectRatio - declared.width / declared.height).abs() >
                0.02) {
          return declared;
        }
        final rasterWidth = math.max(1, (declared.width * 2).round());
        final rasterHeight = math.max(1, (declared.height * 2).round());
        final recorder = ui.PictureRecorder();
        final canvas = ui.Canvas(
          recorder,
          Rect.fromLTWH(
            0,
            0,
            rasterWidth.toDouble(),
            rasterHeight.toDouble(),
          ),
        );
        canvas.scale(
          rasterWidth / sourceSize.width,
          rasterHeight / sourceSize.height,
        );
        canvas.drawPicture(pictureInfo.picture);
        final rasterPicture = recorder.endRecording();
        try {
          final image = await rasterPicture.toImage(
            rasterWidth,
            rasterHeight,
          );
          try {
            final bytes = await image.toByteData(
            format: ui.ImageByteFormat.rawRgba,
          );
          if (bytes == null) return declared;

          var minX = rasterWidth;
          var minY = rasterHeight;
          var maxX = -1;
          var maxY = -1;
          for (var y = 0; y < rasterHeight; y++) {
            for (var x = 0; x < rasterWidth; x++) {
              final alphaOffset = (y * rasterWidth + x) * 4 + 3;
              if (bytes.getUint8(alphaOffset) == 0) continue;
              if (x < minX) minX = x;
              if (y < minY) minY = y;
              if (x > maxX) maxX = x;
              if (y > maxY) maxY = y;
            }
          }
          if (maxX < minX || maxY < minY) return declared;

          final pixelBounds = Rect.fromLTRB(
            minX.toDouble(),
            minY.toDouble(),
            (maxX + 1).toDouble(),
            (maxY + 1).toDouble(),
          );
          return MushafViewBoxFitter.fit(
                declaredViewBox: declared,
                pixelBounds: pixelBounds,
                rasterSize: Size(
                  rasterWidth.toDouble(),
                  rasterHeight.toDouble(),
                ),
              ) ??
              declared;
          } finally {
            image.dispose();
          }
        } finally {
          rasterPicture.dispose();
        }
      } finally {
        pictureInfo.picture.dispose();
      }
    } catch (error) {
      debugPrint('Opening Mushaf page fit failed; using source viewBox: $error');
      return declared;
    }
  }

  String _svgWithViewBox(String svg, Rect viewBox) {
    final value = [
      viewBox.left.toStringAsFixed(4),
      viewBox.top.toStringAsFixed(4),
      viewBox.width.toStringAsFixed(4),
      viewBox.height.toStringAsFixed(4),
    ].join(' ');
    return svg.replaceFirst(
      RegExp(r'viewBox\s*=\s*["\x27][^"\x27]*["\x27]'),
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
                _displayViewBoxFuture ??= _displayViewBox(svg, viewBox);
                return FutureBuilder<Rect>(
                  future: _displayViewBoxFuture!,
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
                          // Quran.ws page SVGs contain transparent paper
                          // areas and dark printed glyphs. The app scaffold is
                          // deep emerald; rendering the transparent SVG directly
                          // over it makes the actual Mushaf almost invisible.
                          // Give the original artwork a warm, opaque paper
                          // surface without tinting/recoloring any Quran glyph.
                          child: Container(
                            decoration: BoxDecoration(
                              color: AppColors.paper,
                              border: Border.all(
                                color: const Color(0xFFD7C99F),
                                width: 0.8,
                              ),
                              borderRadius: BorderRadius.circular(3),
                              boxShadow: const [
                                BoxShadow(
                                  color: Color(0x33000000),
                                  blurRadius: 8,
                                  offset: Offset(0, 2),
                                ),
                              ],
                            ),
                            clipBehavior: Clip.antiAlias,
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
