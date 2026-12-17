import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../services/mushaf_page_cache.dart';

/// A single printed Mushaf page. It downloads once, then reads the same
/// riwaya-specific file from application storage for offline use.
class MushafPageArtwork extends StatefulWidget {
  const MushafPageArtwork({
    super.key,
    required this.riwaya,
    required this.page,
  });

  final String riwaya;
  final int page;

  @override
  State<MushafPageArtwork> createState() => _MushafPageArtworkState();
}

class _MushafPageArtworkState extends State<MushafPageArtwork> {
  late Future<File> _pageFuture;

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
    _pageFuture = MushafPageCache.instance.pageFile(
      widget.riwaya,
      widget.page,
    );
  }

  void _retry() {
    setState(_load);
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<File>(
      future: _pageFuture,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(28),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.cloud_off_rounded,
                      color: Color(0xFF9B6B36), size: 38),
                  const SizedBox(height: 12),
                  const Text(
                    'تعذر تحميل صفحة المصحف. تحقق من اتصال الإنترنت ثم أعد المحاولة.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Color(0xFF604A32),
                      fontSize: 14,
                      height: 1.7,
                    ),
                  ),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    onPressed: _retry,
                    icon: const Icon(Icons.refresh_rounded),
                    label: const Text('إعادة المحاولة'),
                  ),
                ],
              ),
            ),
          );
        }

        final file = snapshot.data;
        if (file == null) {
          return const Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircularProgressIndicator(color: Color(0xFF9B783E)),
                SizedBox(height: 14),
                Text(
                  'جارٍ تحميل الصفحة وحفظها للقراءة دون إنترنت…',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Color(0xFF604A32),
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          );
        }

        return LayoutBuilder(
          builder: (context, constraints) => Center(
            child: SvgPicture.file(
              file,
              width: constraints.maxWidth,
              height: constraints.maxHeight,
              fit: BoxFit.contain,
              alignment: Alignment.center,
              placeholderBuilder: (_) => const Center(
                child: CircularProgressIndicator(
                    color: Color(0xFF9B783E)),
              ),
              errorBuilder: (context, error, stackTrace) => Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text(
                        'تعذر عرض هذه الصفحة. أعد تحميلها.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Color(0xFF604A32)),
                      ),
                      const SizedBox(height: 10),
                      FilledButton.icon(
                        onPressed: () async {
                          await MushafPageCache.instance.removeCorruptPage(
                            widget.riwaya,
                            widget.page,
                          );
                          if (mounted) _retry();
                        },
                        icon: const Icon(Icons.refresh_rounded),
                        label: const Text('إعادة التحميل'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
