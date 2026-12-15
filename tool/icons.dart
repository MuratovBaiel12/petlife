import 'dart:io';
import 'dart:ui';
import 'package:flutter_test/flutter_test.dart';
import 'package:petlife/ui/art.dart';
import 'package:petlife/ui/theme.dart';

// Rebuild the launcher assets from the original paw. Run with flutter test tool/icons.dart.
void main() {
  test('Rasterize launcher sizes', () async {
    final sizes = <String, int>{
      'web/favicon.png': 32,
      for (final size in [192, 512])
        for (final variant in ['', 'maskable-'])
          'web/icons/Icon-$variant$size.png': size,
      for (final entry in {
        'mdpi': 48,
        'hdpi': 72,
        'xhdpi': 96,
        'xxhdpi': 144,
        'xxxhdpi': 192,
      }.entries)
        'android/app/src/main/res/mipmap-${entry.key}/ic_launcher.png':
            entry.value,
    };
    for (final path in [
      'ios/Runner/Assets.xcassets/AppIcon.appiconset',
      'macos/Runner/Assets.xcassets/AppIcon.appiconset',
    ]) {
      for (final file in Directory(path).listSync().whereType<File>()) {
        if (!file.path.endsWith('.png')) continue;
        final image = await instantiateImageCodec(await file.readAsBytes());
        final frame = await image.getNextFrame();
        sizes[file.path] = frame.image.width;
        frame.image.dispose();
        image.dispose();
      }
    }
    Future<List<int>> icon(int size) async {
      final recorder = PictureRecorder();
      final canvas = Canvas(recorder)
        ..drawColor(cream, BlendMode.src)
        ..scale(size / 100)
        ..translate(14, 17.6);
      const GlyphPainter(Glyph.paw).paint(canvas, const Size(72, 64.8));
      final picture = recorder.endRecording();
      final image = await picture.toImage(size, size);
      final png = await image.toByteData(format: ImageByteFormat.png);
      image.dispose();
      picture.dispose();
      return png!.buffer.asUint8List();
    }

    for (final entry in sizes.entries) {
      await File(entry.key).writeAsBytes(await icon(entry.value));
    }
    final png = await icon(256);
    await File('windows/runner/resources/app_icon.ico').writeAsBytes([
      0,
      0,
      1,
      0,
      1,
      0,
      0,
      0,
      0,
      0,
      1,
      0,
      32,
      0,
      for (int i = 0; i < 4; i++) (png.length >> (8 * i)) & 255,
      22,
      0,
      0,
      0,
      ...png,
    ]);
  });
}
