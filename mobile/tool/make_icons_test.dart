// Redraws every app icon from the designer's mark, assets/brand/logo.png, at
// each file's current size, as the web app logo kit shows them: the mark on a
// white tile. Run after the logo changes:
//   flutter test tool/make_icons_test.dart
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// bare: the mark alone on transparent, for browser tabs.
/// tile: a white rounded square, for the web and the Android launch screen.
/// circle: a white circle, for the Android launcher.
/// square: an opaque white square for iOS, which rounds icons itself.
/// maskable: an opaque white square with the mark well inside the safe zone,
/// for Android and browsers that crop icons to their own shape.
enum _Shape { bare, tile, circle, square, maskable }

void main() {
  test('app icons', () async {
    final logo = await _decode('assets/brand/logo.png');
    final targets = <String, _Shape>{
      'web/favicon.png': _Shape.bare,
      'web/icons/Icon-192.png': _Shape.tile,
      'web/icons/Icon-512.png': _Shape.tile,
      'web/icons/Icon-maskable-192.png': _Shape.maskable,
      'web/icons/Icon-maskable-512.png': _Shape.maskable,
      'android/app/src/main/res/drawable-xxxhdpi/splash_logo.png': _Shape.tile,
      for (final d in ['mdpi', 'hdpi', 'xhdpi', 'xxhdpi', 'xxxhdpi'])
        'android/app/src/main/res/mipmap-$d/ic_launcher.png': _Shape.circle,
      for (final f in Directory(
        'ios/Runner/Assets.xcassets/AppIcon.appiconset',
      ).listSync().whereType<File>().where((f) => f.path.endsWith('.png')))
        f.path.replaceAll(r'\', '/'): _Shape.square,
    };

    for (final MapEntry(key: path, value: shape) in targets.entries) {
      final file = File(path);
      final old = file.readAsBytesSync();
      final width = ByteData.sublistView(old, 16, 20).getUint32(0);
      // iOS rejects icons with an alpha channel.
      final opaque = old[25] == 2;

      final recorder = ui.PictureRecorder();
      _paint(Canvas(recorder), logo, width.toDouble(), shape);
      final image = await recorder.endRecording().toImage(width, width);
      if (opaque) {
        final rgba = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
        file.writeAsBytesSync(_rgbPng(rgba!.buffer.asUint8List(), width));
      } else {
        final png = await image.toByteData(format: ui.ImageByteFormat.png);
        file.writeAsBytesSync(png!.buffer.asUint8List());
      }
    }
  });
}

Future<ui.Image> _decode(String path) async {
  final codec = await ui.instantiateImageCodec(File(path).readAsBytesSync());
  return (await codec.getNextFrame()).image;
}

void _paint(Canvas canvas, ui.Image logo, double size, _Shape shape) {
  final full = Rect.fromLTWH(0, 0, size, size);
  final white = Paint()
    ..color = Colors.white
    ..isAntiAlias = true;
  switch (shape) {
    case _Shape.bare:
      break;
    case _Shape.tile:
      canvas.drawRRect(
        RRect.fromRectAndRadius(full, Radius.circular(size * 0.22)),
        white,
      );
    case _Shape.circle:
      canvas.drawOval(full, white);
    case _Shape.square:
    case _Shape.maskable:
      canvas.drawRect(full, white);
  }
  // How much of the icon the mark fills.
  final fill = switch (shape) {
    _Shape.bare => 1.0,
    _Shape.tile || _Shape.square => 0.72,
    _Shape.circle => 0.66,
    _Shape.maskable => 0.58,
  };
  canvas.drawImageRect(
    logo,
    Rect.fromLTWH(0, 0, logo.width.toDouble(), logo.height.toDouble()),
    full.deflate(size * (1 - fill) / 2),
    Paint()
      ..filterQuality = FilterQuality.high
      ..isAntiAlias = true,
  );
}

/// A PNG with no alpha channel, which dart:ui cannot write.
Uint8List _rgbPng(Uint8List rgba, int width) {
  final rows = BytesBuilder();
  for (var y = 0; y < width; y++) {
    rows.addByte(0);
    for (var x = 0; x < width; x++) {
      final i = (y * width + x) * 4;
      rows.add(rgba.sublist(i, i + 3));
    }
  }
  final header = ByteData(13)
    ..setUint32(0, width)
    ..setUint32(4, width)
    ..setUint8(8, 8)
    ..setUint8(9, 2);
  return (BytesBuilder()
        ..add([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A])
        ..add(_chunk('IHDR', header.buffer.asUint8List()))
        ..add(_chunk('IDAT', ZLibCodec().encode(rows.takeBytes())))
        ..add(_chunk('IEND', const [])))
      .takeBytes();
}

List<int> _chunk(String type, List<int> data) {
  final body = [...type.codeUnits, ...data];
  final out = ByteData(8 + data.length + 4)..setUint32(0, data.length);
  final bytes = out.buffer.asUint8List()..setAll(4, body);
  out.setUint32(8 + data.length, _crc(body));
  return bytes;
}

int _crc(List<int> bytes) {
  var c = 0xFFFFFFFF;
  for (final b in bytes) {
    c ^= b;
    for (var k = 0; k < 8; k++) {
      c = (c & 1) != 0 ? 0xEDB88320 ^ (c >> 1) : c >> 1;
    }
  }
  return c ^ 0xFFFFFFFF;
}
