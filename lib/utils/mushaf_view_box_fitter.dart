import 'dart:math' as math;
import 'dart:ui';

/// Converts rasterized, visible SVG artwork bounds back into the source
/// viewBox coordinate system. A small safety margin preserves page ornaments
/// and anti-aliased edges; large/full-page artwork keeps its declared box.
class MushafViewBoxFitter {
  MushafViewBoxFitter._();

  static Rect? fit({
    required Rect declaredViewBox,
    required Rect pixelBounds,
    required Size rasterSize,
    double paddingFraction = 0.035,
    double minimumPadding = 5,
  }) {
    if (declaredViewBox.isEmpty ||
        rasterSize.isEmpty ||
        pixelBounds.isEmpty ||
        !declaredViewBox.left.isFinite ||
        !declaredViewBox.top.isFinite ||
        !declaredViewBox.width.isFinite ||
        !declaredViewBox.height.isFinite) {
      return null;
    }

    final scaleX = declaredViewBox.width / rasterSize.width;
    final scaleY = declaredViewBox.height / rasterSize.height;
    final content = Rect.fromLTRB(
      declaredViewBox.left + pixelBounds.left * scaleX,
      declaredViewBox.top + pixelBounds.top * scaleY,
      declaredViewBox.left + pixelBounds.right * scaleX,
      declaredViewBox.top + pixelBounds.bottom * scaleY,
    ).intersect(declaredViewBox);

    if (content.isEmpty ||
        content.width <= 0 ||
        content.height <= 0 ||
        content.width / declaredViewBox.width > 0.92 &&
            content.height / declaredViewBox.height > 0.92) {
      return declaredViewBox;
    }

    final padX = math.max(minimumPadding, content.width * paddingFraction);
    final padY = math.max(minimumPadding, content.height * paddingFraction);
    final fitted = Rect.fromLTRB(
      content.left - padX,
      content.top - padY,
      content.right + padX,
      content.bottom + padY,
    ).intersect(declaredViewBox);

    if (fitted.isEmpty || fitted.width <= 0 || fitted.height <= 0) {
      return null;
    }
    return fitted;
  }
}
