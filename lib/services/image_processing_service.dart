import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;

/// Cross-platform client-side image processor (Web, Android, iOS).
///
/// Operates strictly on [Uint8List] bytes (no `dart:io` `File` usage) to:
/// 1. Accept raw smartphone photos up to 10 MB and bake EXIF orientation.
/// 2. Resize proportionally so width and height are at most 1280 px.
/// 3. Bake a subtle, plain-text, low-contrast semi-transparent "ResaleHub"
///    watermark in the bottom-right corner (no pill or solid background).
/// 4. Compress to ~75% JPEG quality (~80 KB - 150 KB typical output).
class ImageProcessingService {
  static const int maxPhotosPerListing = 5;
  static const int maxRawFileSizeBytes = 10 * 1024 * 1024; // 10 MB
  static const int maxDimension = 1280;
  static const int avatarDimension = 320;
  static const int defaultJpegQuality = 75;
  static const int _fallbackJpegQuality = 64;
  static const int _softMaxOutputBytes = 175 * 1024;
  static const int _softMaxAvatarBytes = 45 * 1024;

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

  /// Center-crops to a 1:1 square, shrinks to at most 320x320 px (no watermark),
  /// and compresses to a lightweight JPEG (~15 KB - 45 KB) to save storage space.
  static Future<Uint8List> processAvatar(Uint8List rawBytes) async {
    validateRawSize(rawBytes);

    if (!kIsWeb) {
      return compute(_processAvatarBytesSync, rawBytes);
    }

    await Future<void>.delayed(const Duration(milliseconds: 16));
    return _processAvatarBytesSync(rawBytes);
  }
}

Uint8List _processAvatarBytesSync(Uint8List rawBytes) {
  final decoded = img.decodeImage(rawBytes);
  if (decoded == null) {
    throw ArgumentError('Unsupported or corrupted image format.');
  }

  // 1. Normalize smartphone EXIF rotation
  img.Image working = img.bakeOrientation(decoded);

  // 2. Center-crop to 1:1 square so circular avatars never stretch or store wasted edges
  final side = math.min(working.width, working.height);
  if (working.width != working.height) {
    final offsetX = (working.width - side) ~/ 2;
    final offsetY = (working.height - side) ~/ 2;
    working = img.copyCrop(
      working,
      x: offsetX,
      y: offsetY,
      width: side,
      height: side,
    );
  }

  // 3. Downscale to max 320x320 px (never upscale small images)
  if (working.width > ImageProcessingService.avatarDimension) {
    working = img.copyResize(
      working,
      width: ImageProcessingService.avatarDimension,
      height: ImageProcessingService.avatarDimension,
      interpolation: img.Interpolation.linear,
    );
  }

  // Ensure 3-channel RGB for clean JPEG encoding (flatten alpha over white)
  if (working.numChannels != 3) {
    final rgb = img.Image(width: working.width, height: working.height);
    for (int y = 0; y < working.height; y++) {
      for (int x = 0; x < working.width; x++) {
        final p = working.getPixel(x, y);
        final a = working.numChannels == 4 ? (p.a / 255.0).clamp(0.0, 1.0) : 1.0;
        final inv = 1.0 - a;
        rgb.setPixelRgb(
          x,
          y,
          (p.r * a + 255 * inv).round().clamp(0, 255),
          (p.g * a + 255 * inv).round().clamp(0, 255),
          (p.b * a + 255 * inv).round().clamp(0, 255),
        );
      }
    }
    working = rgb;
  }

  // 4. Compress JPEG (~15-35 KB typical; step down slightly if > 45 KB)
  Uint8List encoded = Uint8List.fromList(
    img.encodeJpg(working, quality: ImageProcessingService.defaultJpegQuality),
  );
  if (encoded.lengthInBytes > ImageProcessingService._softMaxAvatarBytes) {
    encoded = Uint8List.fromList(
      img.encodeJpg(working, quality: 62),
    );
  }
  return encoded;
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

  // 3. Bake subtle plain-text bottom-right "ResaleHub" watermark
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
  if (w < 64 || h < 40) return;

  // Render high-res glyphs with arial48 in scratch RGBA buffer, then scale down
  // proportionally (~11.5% of image width, ~147px wide on 1280px photos) for
  // crisp, readable plain-text watermark without any background pill.
  final scratch = img.Image(width: 420, height: 96, numChannels: 4);
  img.drawString(
    scratch,
    'ResaleHub',
    font: img.arial48,
    x: 6,
    y: 6,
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

  final cropped = img.copyCrop(
    scratch,
    x: minX,
    y: minY,
    width: maxX - minX + 1,
    height: maxY - minY + 1,
  );

  // Target balanced width: ~11.5% of image width (clamped 84px..148px)
  final targetW = (w * 0.115).round().clamp(84, 148);
  final glyphImg = targetW != cropped.width
      ? img.copyResize(
          cropped,
          width: targetW,
          interpolation: img.Interpolation.linear,
        )
      : cropped;

  final textW = glyphImg.width;
  final textH = glyphImg.height;

  final minDim = math.min(w, h);
  int marginX = (minDim * 0.02).round().clamp(14, 24);
  int marginY = (minDim * 0.018).round().clamp(12, 20);
  if (textW + marginX * 2 > w) {
    marginX = math.max(4, (w - textW) ~/ 2);
  }
  if (textH + marginY * 2 > h) {
    marginY = math.max(4, (h - textH) ~/ 2);
  }

  final startX = math.max(0, w - textW - marginX);
  final startY = math.max(0, h - textH - marginY);

  // Plain-text balanced semi-transparent blend (no box or dot):
  // - Soft 1px shadow (30% opacity) so bright photos stay clearly readable
  // - Clean semi-transparent white letters (56% opacity)
  for (int gy = 0; gy < textH; gy++) {
    for (int gx = 0; gx < textW; gx++) {
      final glyphAlpha = glyphImg.getPixel(gx, gy).a / 255.0;
      if (glyphAlpha <= 0.01) continue;

      _blendPixel(
        canvas,
        startX + gx + 1,
        startY + gy + 1,
        0,
        0,
        0,
        glyphAlpha * 0.30,
      );

      _blendPixel(
        canvas,
        startX + gx,
        startY + gy,
        255,
        255,
        255,
        glyphAlpha * 0.56,
      );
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
