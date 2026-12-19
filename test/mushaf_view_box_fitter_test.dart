import 'dart:ui';

import 'package:aqim/utils/mushaf_view_box_fitter.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const declared = Rect.fromLTWH(-53.31, -198.47, 345, 550);
  const rasterSize = Size(690, 1100);

  test('fits visible artwork with padding inside the original source viewBox',
      () {
    const pixels = Rect.fromLTRB(120, 150, 570, 900);
    final fitted = MushafViewBoxFitter.fit(
      declaredViewBox: declared,
      pixelBounds: pixels,
      rasterSize: rasterSize,
    );

    expect(fitted, isNotNull);
    expect(fitted!.left, greaterThan(declared.left));
    expect(fitted.top, greaterThan(declared.top));
    expect(fitted.right, lessThan(declared.right));
    expect(fitted.bottom, lessThan(declared.bottom));

    final sourceContent = Rect.fromLTRB(
      declared.left + pixels.left * declared.width / rasterSize.width,
      declared.top + pixels.top * declared.height / rasterSize.height,
      declared.left + pixels.right * declared.width / rasterSize.width,
      declared.top + pixels.bottom * declared.height / rasterSize.height,
    );
    expect(fitted.contains(sourceContent.topLeft), isTrue);
    expect(fitted.contains(sourceContent.bottomRight), isTrue);
  });

  test('keeps the declared box when artwork already fills the page', () {
    final fitted = MushafViewBoxFitter.fit(
      declaredViewBox: declared,
      pixelBounds: const Rect.fromLTWH(0, 0, 690, 1100),
      rasterSize: rasterSize,
    );
    expect(fitted, declared);
  });

  test('rejects empty raster bounds safely', () {
    final fitted = MushafViewBoxFitter.fit(
      declaredViewBox: declared,
      pixelBounds: Rect.zero,
      rasterSize: rasterSize,
    );
    expect(fitted, isNull);
  });
}
