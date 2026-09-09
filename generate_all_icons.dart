import 'dart:io';
import 'dart:typed_data';
import 'package:image/image.dart' as img;

void main() {
  print('=== Generating Rounded Icons for All Platforms ===');

  // 1. Source image
  final srcPath = r'C:\Users\bhara\.gemini\antigravity-ide\brain\5f61fdd5-170f-4011-830b-acfdef9abb4e\.user_uploaded\media_1788807346960.jpg';
  final bytes = File(srcPath).readAsBytesSync();
  final src = img.decodeImage(bytes)!;
  final w = src.width;
  final h = src.height;

  // 2. Flood-fill from corners to find exterior black pixels
  final isExterior = List<bool>.filled(w * h, false);
  final queue = <int>[];

  void addIfBlack(int x, int y) {
    if (x < 0 || x >= w || y < 0 || y >= h) return;
    final idx = y * w + x;
    if (isExterior[idx]) return;
    final p = src.getPixel(x, y);
    final brightness = p.r + p.g + p.b;
    if (brightness < 30) {
      isExterior[idx] = true;
      queue.add(idx);
    }
  }

  addIfBlack(0, 0);
  addIfBlack(w - 1, 0);
  addIfBlack(0, h - 1);
  addIfBlack(w - 1, h - 1);

  int head = 0;
  while (head < queue.length) {
    final idx = queue[head++];
    final cx = idx % w;
    final cy = idx ~/ w;

    addIfBlack(cx + 1, cy);
    addIfBlack(cx - 1, cy);
    addIfBlack(cx, cy + 1);
    addIfBlack(cx, cy - 1);
  }

  // 3. Create transparent rounded squircle icon (transparent corners)
  final transparentIcon = img.Image(width: w, height: h, numChannels: 4);

  // Also create iOS icon with #053D25 in corners (no alpha, seamless squircle)
  final iosIcon = img.Image(width: w, height: h, numChannels: 4);
  const bgR = 5, bgG = 61, bgB = 37; // #053D25

  for (int y = 0; y < h; y++) {
    for (int x = 0; x < w; x++) {
      int interiorCount = 0;
      int nearR = 0, nearG = 0, nearB = 0;
      bool foundInterior = false;

      for (int dy = -2; dy <= 2; dy++) {
        for (int dx = -2; dx <= 2; dx++) {
          final nx = x + dx;
          final ny = y + dy;
          if (nx >= 0 && nx < w && ny >= 0 && ny < h) {
            if (!isExterior[ny * w + nx]) {
              interiorCount++;
              if (!foundInterior) {
                final np = src.getPixel(nx, ny);
                nearR = np.r.toInt();
                nearG = np.g.toInt();
                nearB = np.b.toInt();
                foundInterior = true;
              }
            }
          }
        }
      }

      if (interiorCount == 0) {
        transparentIcon.setPixelRgba(x, y, 0, 0, 0, 0);
        iosIcon.setPixelRgba(x, y, bgR, bgG, bgB, 255);
      } else if (interiorCount == 25) {
        final p = src.getPixel(x, y);
        final r = p.r.toInt();
        final g = p.g.toInt();
        final b = p.b.toInt();
        transparentIcon.setPixelRgba(x, y, r, g, b, 255);
        iosIcon.setPixelRgba(x, y, r, g, b, 255);
      } else {
        final alpha = (interiorCount / 25.0 * 255).round();
        transparentIcon.setPixelRgba(x, y, nearR, nearG, nearB, alpha);
        // Blend on iOS background
        final factor = alpha / 255.0;
        final ir = (nearR * factor + bgR * (1 - factor)).round();
        final ig = (nearG * factor + bgG * (1 - factor)).round();
        final ib = (nearB * factor + bgB * (1 - factor)).round();
        iosIcon.setPixelRgba(x, y, ir, ig, ib, 255);
      }
    }
  }

  // 4. Save primary asset icons
  final transPngBytes = img.encodePng(transparentIcon);
  File('assets/images/app_icon.png').writeAsBytesSync(transPngBytes);
  File('assets/images/logo.png').writeAsBytesSync(transPngBytes);
  File('assets/images/favicon.png').writeAsBytesSync(transPngBytes);
  File('assets/images/app_icon_ios.png').writeAsBytesSync(img.encodePng(iosIcon));
  print('Saved assets/images/app_icon.png, logo.png, favicon.png, app_icon_ios.png');

  // 5. Save Web icons
  File('web/favicon.png').writeAsBytesSync(transPngBytes);
  File('web/logo.png').writeAsBytesSync(transPngBytes);

  final webSizes = {
    'web/favicon_16.png': 16,
    'web/favicon_32.png': 32,
    'web/favicon_64.png': 64,
    'web/favicon_192.png': 192,
    'web/icons/Icon-192.png': 192,
    'web/icons/Icon-512.png': 512,
  };

  for (final entry in webSizes.entries) {
    final resized = img.copyResize(transparentIcon, width: entry.value, height: entry.value, interpolation: img.Interpolation.cubic);
    File(entry.key).writeAsBytesSync(img.encodePng(resized));
  }

  // Web maskable icons (use iOS version so safe zone is respected with solid dark green bg)
  for (final entry in {'web/icons/Icon-maskable-192.png': 192, 'web/icons/Icon-maskable-512.png': 512}.entries) {
    final resized = img.copyResize(iosIcon, width: entry.value, height: entry.value, interpolation: img.Interpolation.cubic);
    File(entry.key).writeAsBytesSync(img.encodePng(resized));
  }
  print('Saved Web icons');

  // 6. Save Windows ICO
  // An ICO with sizes 16, 32, 48, 64, 128, 256
  final icoImages = <img.Image>[];
  for (final sz in [16, 32, 48, 64, 128, 256]) {
    icoImages.add(img.copyResize(transparentIcon, width: sz, height: sz, interpolation: img.Interpolation.cubic));
  }
  final icoBytes = img.encodeIco(icoImages.last, singleFrame: false);
  // Using encodeIco on the list of frames
  final multiIcoBytes = _buildMultiIco(icoImages);
  File('windows/runner/resources/app_icon.ico').writeAsBytesSync(multiIcoBytes);
  print('Saved windows/runner/resources/app_icon.ico');

  // 7. Save macOS icons
  final macosSizes = {
    'macos/Runner/Assets.xcassets/AppIcon.appiconset/app_icon_16.png': 16,
    'macos/Runner/Assets.xcassets/AppIcon.appiconset/app_icon_32.png': 32,
    'macos/Runner/Assets.xcassets/AppIcon.appiconset/app_icon_64.png': 64,
    'macos/Runner/Assets.xcassets/AppIcon.appiconset/app_icon_128.png': 128,
    'macos/Runner/Assets.xcassets/AppIcon.appiconset/app_icon_256.png': 256,
    'macos/Runner/Assets.xcassets/AppIcon.appiconset/app_icon_512.png': 512,
    'macos/Runner/Assets.xcassets/AppIcon.appiconset/app_icon_1024.png': 1024,
  };
  for (final entry in macosSizes.entries) {
    final resized = (entry.value == 1024) ? transparentIcon : img.copyResize(transparentIcon, width: entry.value, height: entry.value, interpolation: img.Interpolation.cubic);
    File(entry.key).writeAsBytesSync(img.encodePng(resized));
  }
  print('Saved macOS icons');

  // 8. Save iOS icons
  final iosSizes = {
    'ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-1024x1024@1x.png': 1024,
    'ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-83.5x83.5@2x.png': 167,
    'ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-76x76@2x.png': 152,
    'ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-76x76@1x.png': 76,
    'ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-72x72@2x.png': 144,
    'ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-72x72@1x.png': 72,
    'ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-60x60@3x.png': 180,
    'ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-60x60@2x.png': 120,
    'ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-57x57@2x.png': 114,
    'ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-57x57@1x.png': 57,
    'ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-50x50@2x.png': 100,
    'ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-50x50@1x.png': 50,
    'ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-40x40@3x.png': 120,
    'ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-40x40@2x.png': 80,
    'ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-40x40@1x.png': 40,
    'ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-29x29@3x.png': 87,
    'ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-29x29@2x.png': 58,
    'ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-29x29@1x.png': 29,
    'ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-20x20@3x.png': 60,
    'ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-20x20@2x.png': 40,
    'ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-20x20@1x.png': 20,
  };
  for (final entry in iosSizes.entries) {
    final resized = (entry.value == 1024) ? iosIcon : img.copyResize(iosIcon, width: entry.value, height: entry.value, interpolation: img.Interpolation.cubic);
    File(entry.key).writeAsBytesSync(img.encodePng(resized));
  }
  print('Saved iOS icons');

  // 9. Save Android Icons:
  // Legacy icons (ic_launcher.png AND ic_launcher_round.png)
  final androidMipmaps = {
    'mdpi': 48,
    'hdpi': 72,
    'xhdpi': 96,
    'xxhdpi': 144,
    'xxxhdpi': 192,
  };

  for (final entry in androidMipmaps.entries) {
    final density = entry.key;
    final sz = entry.value;
    final resized = img.copyResize(transparentIcon, width: sz, height: sz, interpolation: img.Interpolation.cubic);
    final pngData = img.encodePng(resized);

    File('android/app/src/main/res/mipmap-$density/ic_launcher.png').writeAsBytesSync(pngData);
    File('android/app/src/main/res/mipmap-$density/ic_launcher_round.png').writeAsBytesSync(pngData);
  }
  print('Saved Android mipmap ic_launcher.png and ic_launcher_round.png');

  // Adaptive icon foregrounds:
  // drawable-*/ic_launcher_foreground.png
  final androidDrawables = {
    'mdpi': 108,
    'hdpi': 162,
    'xhdpi': 216,
    'xxhdpi': 324,
    'xxxhdpi': 432,
  };

  for (final entry in androidDrawables.entries) {
    final density = entry.key;
    final sz = entry.value;
    final resized = img.copyResize(transparentIcon, width: sz, height: sz, interpolation: img.Interpolation.cubic);
    File('android/app/src/main/res/drawable-$density/ic_launcher_foreground.png').writeAsBytesSync(img.encodePng(resized));
  }
  print('Saved Android drawable ic_launcher_foreground.png');

  // 10. Update SVGs
  final svgContent = _generateSvg();
  File('resalehub_icon.svg').writeAsStringSync(svgContent);
  File('assets/resalehub_icon.svg').writeAsStringSync(svgContent);
  File('assets/images/resalehub_icon.svg').writeAsStringSync(svgContent);
  print('Saved resalehub_icon.svg in root, assets, and assets/images');

  print('=== All Platform Icons Successfully Generated! ===');
}

Uint8List _buildMultiIco(List<img.Image> images) {
  // Simple multi-image ICO container
  // ICO header: 6 bytes (2 reserved = 0, 2 type = 1, 2 count = N)
  // Each entry: 16 bytes (width, height, colors, reserved, planes, bpp, size, offset)
  // Data: PNG encoded bytes for each image
  final encodedPngs = images.map((im) => img.encodePng(im)).toList();
  final count = images.length;
  final headerSize = 6 + count * 16;

  int currentOffset = headerSize;
  final byteBuilder = BytesBuilder();

  // Header
  final header = ByteData(6);
  header.setUint16(0, 0, Endian.little); // reserved
  header.setUint16(2, 1, Endian.little); // ICO type
  header.setUint16(4, count, Endian.little);
  byteBuilder.add(header.buffer.asUint8List());

  // Directory entries
  for (int i = 0; i < count; i++) {
    final im = images[i];
    final png = encodedPngs[i];
    final entry = ByteData(16);
    entry.setUint8(0, im.width >= 256 ? 0 : im.width);
    entry.setUint8(1, im.height >= 256 ? 0 : im.height);
    entry.setUint8(2, 0); // palette colors
    entry.setUint8(3, 0); // reserved
    entry.setUint16(4, 1, Endian.little); // color planes
    entry.setUint16(6, 32, Endian.little); // bpp
    entry.setUint32(8, png.length, Endian.little); // data size
    entry.setUint32(12, currentOffset, Endian.little); // data offset
    byteBuilder.add(entry.buffer.asUint8List());
    currentOffset += png.length;
  }

  // Data blocks
  for (final png in encodedPngs) {
    byteBuilder.add(png);
  }

  return byteBuilder.toBytes();
}

String _generateSvg() {
  return '''<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1024 1024" width="100%" height="100%">
  <defs>
    <radialGradient id="bgGrad" cx="50%" cy="50%" r="65%" fx="50%" fy="45%">
      <stop offset="0%" stop-color="#025630"/>
      <stop offset="60%" stop-color="#013d22"/>
      <stop offset="100%" stop-color="#002414"/>
    </radialGradient>
  </defs>
  <!-- Rounded squircle background (~22% corner radius) -->
  <rect width="1024" height="1024" rx="224" ry="224" fill="url(#bgGrad)"/>

  <!-- Resale Text -->
  <text x="512" y="505" text-anchor="middle"
        font-family="system-ui, -apple-system, 'Segoe UI', Roboto, sans-serif"
        font-weight="900" font-size="228" fill="#ffffff" letter-spacing="-6">Resale</text>

  <!-- Hub Text -->
  <text x="512" y="720" text-anchor="middle"
        font-family="system-ui, -apple-system, 'Segoe UI', Roboto, sans-serif"
        font-weight="900" font-size="235" fill="#00E676" letter-spacing="-5">Hub</text>
</svg>
''';
}
