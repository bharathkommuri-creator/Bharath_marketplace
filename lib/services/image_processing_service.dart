import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;

/// Cross-platform client-side image processor (Web, Android, iOS).
///
/// Operates strictly on [Uint8List] bytes (no `dart:io` `File` usage) to:
/// 1. Accept raw smartphone photos up to 10 MB and bake EXIF orientation.
/// 2. Resize proportionally so width and height are at most 1280 px.
/// 3. Bake a permanent, semi-transparent "ResaleHub" watermark in the
///    bottom-right corner inside a dark translucent pill with an emerald dot.
/// 4. Compress to ~75% JPEG quality (~80 KB - 150 KB typical output).
class ImageProcessingService {
  static const int maxPhotosPerListing = 5;
  static const int maxRawFileSizeBytes = 10 * 1024 * 1024; // 10 MB
  static const int maxDimension = 1280;
  static const int defaultJpegQuality = 75;
  static const int _fallbackJpegQuality = 64;
  static const int _softMaxOutputBytes = 175 * 1024;

  /// Validates that [rawBytes] does not exceed the 10 MB raw upload limit.
  static void validateRawSize(Uint8List rawBytes) {
    if (rawBytes.isEmpty) {
      throw ArgumentError('Selected image file is empty.');
    }
    if (rawBytes.lengthInBytes > maxRawFileSizeBytes) {
      throw ArgumentError('Each raw photo must be 10 MB or smaller.');
    }
  }

  /// Resizes, watermarks (bottom-right), and JPEG-compresses [rawBytes].
  static Future<Uint8List> processAndWatermark(Uint8List rawBytes) async {
    validateRawSize(rawBytes);

    if (!kIsWeb) {
      return compute(_processBytesSync, rawBytes);
    }

    // Yield a frame on Web so loading spinners repaint smoothly before work.
    await Future<void>.delayed(const Duration(milliseconds: 16));
    return _processBytesSync(rawBytes);
  }
}

Uint8List _processBytesSync(Uint8List rawBytes) {
  final decoded = img.decodeImage(rawBytes);
  if (decoded == null) {
    throw ArgumentError('Unsupported or corrupted image format.');
  }

  // 1. Normalize EXIF orientation from smartphone cameras
  img.Image working = img.bakeOrientation(decoded);

  // 2. Resize proportionally to max 1280px on the longest edge (never upscale)
  if (working.width > ImageProcessingService.maxDimension ||
      working.height > ImageProcessingService.maxDimension) {
    if (working.width >= working.height) {
      working = img.copyResize(
        working,
        width: ImageProcessingService.maxDimension,
        interpolation: img.Interpolation.linear,
      );
    } else {
      working = img.copyResize(
        working,
        height: ImageProcessingService.maxDimension,
        interpolation: img.Interpolation.linear,
      );
    }
  }

  // Ensure RGB/RGBA canvas (convert 1-channel/palette images if needed)
  if (working.numChannels < 3) {
    final rgb = img.Image(width: working.width, height: working.height);
    for (int y = 0; y < working.height; y++) {
      for (int x = 0; x < working.width; x++) {
        final p = working.getPixel(x, y);
        rgb.setPixelRgb(x, y, p.r, p.g, p.b);
      }
    }
    working = rgb;
  }

  // 3. Bake permanent bottom-right "ResaleHub" watermark
  _applyBottomRightWatermark(working);

  // 4. Encode JPEG at ~75% quality; step down slightly if dense scene > ~175 KB
  Uint8List encoded = Uint8List.fromList(
    img.encodeJpg(working, quality: ImageProcessingService.defaultJpegQuality),
  );
  if (encoded.lengthInBytes > ImageProcessingService._softMaxOutputBytes) {
    encoded = Uint8List.fromList(
      img.encodeJpg(working, quality: ImageProcessingService._fallbackJpegQuality),
    );
  }
  return encoded;
}

void _applyBottomRightWatermark(img.Image canvas) {
  final w = canvas.width;
  final h = canvas.height;
  if (w < 48 || h < 32) return;

  final minDim = math.min(w, h);
  final font = w >= 640 ? img.arial24 : img.arial14;

  // Render label into a scratch RGBA buffer to measure exact glyph bounds
  final scratch = img.Image(width: 240, height: 56, numChannels: 4);
  img.drawString(
    scratch,
    'ResaleHub',
    font: font,
    x: 2,
    y: 2,
    color: img.ColorRgba8(255, 255, 255, 255),
  );

  int minX = scratch.width;
  int minY = scratch.height;
  int maxX = -1;
  int maxY = -1;
  for (int y = 0; y < scratch.height; y++) {
    for (int x = 0; x < scratch.width; x++) {
      if (scratch.getPixel(x, y).a > 0) {
        if (x < minX) minX = x;
        if (y < minY) minY = y;
        if (x > maxX) maxX = x;
        if (y > maxY) maxY = y;
      }
    }
  }
  if (maxX < minX || maxY < minY) return;

  final textW = maxX - minX + 1;
  final textH = maxY - minY + 1;

  final padX = w >= 640 ? 12 : 8;
  final padY = w >= 640 ? 7 : 5;
  final dotRadius = w >= 640 ? 4.0 : 3.0;
  final dotGap = w >= 640 ? 7 : 5;
  final dotDiameter = (dotRadius * 2).round();

  final pillW = padX * 2 + dotDiameter + dotGap + textW;
  final pillH = math.max(textH + padY * 2, dotDiameter + padY * 2);

  // Proportional inset strictly in bottom-right corner (16px-24px on standard photos)
  int margin = (minDim * 0.022).round().clamp(16, 24);
  if (pillW + margin * 2 > w) {
    margin = math.max(4, (w - pillW) ~/ 2);
  }
  if (pillH + margin * 2 > h) {
    margin = math.max(4, (h - pillH) ~/ 2);
  }

  final pillX = math.max(0, w - pillW - margin);
  final pillY = math.max(0, h - pillH - margin);
  final radius = pillH / 2.0;

  // Subtle drop shadow (offset +2px, +2px)
  _blendRoundedPill(
    canvas,
    x0: pillX + 2,
    y0: pillY + 2,
    pillW: pillW,
    pillH: pillH,
    radius: radius,
    r: 0,
    g: 0,
    b: 0,
    alpha: 0.24,
  );

  // Dark translucent pill background (#0F172A @ 64% opacity)
  _blendRoundedPill(
    canvas,
    x0: pillX,
    y0: pillY,
    pillW: pillW,
    pillH: pillH,
    radius: radius,
    r: 15,
    g: 23,
    b: 42,
    alpha: 0.64,
  );

  // Emerald Green (#22c55e) brand dot inside left of pill
  final dotCx = pillX + padX + dotRadius;
  final dotCy = pillY + pillH / 2.0;
  _blendCircle(
    canvas,
    cx: dotCx,
    cy: dotCy,
    radius: dotRadius,
    r: 34,
    g: 197,
    b: 94,
    alpha: 0.92,
  );

  // Draw crisp 1px text shadow + semi-transparent white "ResaleHub" glyphs
  final textStartX = pillX + padX + dotDiameter + dotGap;
  final textStartY = pillY + ((pillH - textH) ~/ 2);

  for (int gy = 0; gy < textH; gy++) {
    for (int gx = 0; gx < textW; gx++) {
      final glyphAlpha = scratch.getPixel(minX + gx, minY + gy).a / 255.0;
      if (glyphAlpha <= 0.01) continue;

      // 1px dark shadow for extra legibility
      _blendPixel(
        canvas,
        textStartX + gx + 1,
        textStartY + gy + 1,
        0,
        0,
        0,
        glyphAlpha * 0.45,
      );

      // Semi-transparent white foreground
      _blendPixel(
        canvas,
        textStartX + gx,
        textStartY + gy,
        255,
        255,
        255,
        glyphAlpha * 0.90,
      );
    }
  }
}

void _blendRoundedPill(
  img.Image canvas, {
  required int x0,
  required int y0,
  required int pillW,
  required int pillH,
  required double radius,
  required int r,
  required int g,
  required int b,
  required double alpha,
}) {
  final leftCenter = x0 + radius;
  final rightCenter = x0 + pillW - 1 - radius;
  final centerY = y0 + (pillH - 1) / 2.0;

  final minPy = math.max(0, y0);
  final maxPy = math.min(canvas.height - 1, y0 + pillH - 1);
  final minPx = math.max(0, x0);
  final maxPx = math.min(canvas.width - 1, x0 + pillW - 1);

  for (int py = minPy; py <= maxPy; py++) {
    for (int px = minPx; px <= maxPx; px++) {
      final clampedX = px < leftCenter
          ? leftCenter
          : (px > rightCenter ? rightCenter : px.toDouble());
      final dx = px - clampedX;
      final dy = py - centerY;
      final dist = math.sqrt(dx * dx + dy * dy);
      final coverage = (radius + 0.5 - dist).clamp(0.0, 1.0);
      if (coverage <= 0) continue;
      _blendPixel(canvas, px, py, r, g, b, alpha * coverage);
    }
  }
}

void _blendCircle(
  img.Image canvas, {
  required double cx,
  required double cy,
  required double radius,
  required int r,
  required int g,
  required int b,
  required double alpha,
}) {
  final minX = math.max(0, (cx - radius - 1).floor());
  final maxX = math.min(canvas.width - 1, (cx + radius + 1).ceil());
  final minY = math.max(0, (cy - radius - 1).floor());
  final maxY = math.min(canvas.height - 1, (cy + radius + 1).ceil());

  for (int py = minY; py <= maxY; py++) {
    for (int px = minX; px <= maxX; px++) {
      final dx = px - cx;
      final dy = py - cy;
      final dist = math.sqrt(dx * dx + dy * dy);
      final coverage = (radius + 0.5 - dist).clamp(0.0, 1.0);
      if (coverage <= 0) continue;
      _blendPixel(canvas, px, py, r, g, b, alpha * coverage);
    }
  }
}

void _blendPixel(
  img.Image canvas,
  int x,
  int y,
  int fgR,
  int fgG,
  int fgB,
  double alpha,
) {
  if (x < 0 || x >= canvas.width || y < 0 || y >= canvas.height) return;
  final a = alpha.clamp(0.0, 1.0);
  if (a <= 0) return;

  final p = canvas.getPixel(x, y);
  final inv = 1.0 - a;
  final outR = (p.r * inv + fgR * a).round().clamp(0, 255);
  final outG = (p.g * inv + fgG * a).round().clamp(0, 255);
  final outB = (p.b * inv + fgB * a).round().clamp(0, 255);
  canvas.setPixelRgb(x, y, outR, outG, outB);
}
