// Redraws every app icon from BrandMarkPainter, at each file's current size.
// Run after changing the mark:
//   flutter test tool/make_icons_test.dart
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:subidha360/core/widgets/ui.dart';

enum _Shape { rounded, square, maskable }

void main() {
  test('app icons', () async {
    final targets = <String, _Shape>{
      'assets/brand/logo.png': _Shape.rounded,
      'web/favicon.png': _Shape.rounded,
      'web/icons/Icon-192.png': _Shape.rounded,
      'web/icons/Icon-512.png': _Shape.rounded,
      'web/icons/Icon-maskable-192.png': _Shape.maskable,
      'web/icons/Icon-maskable-512.png': _Shape.maskable,
      'android/app/src/main/res/drawable-xxxhdpi/splash_logo.png':
          _Shape.rounded,
      for (final d in ['mdpi', 'hdpi', 'xhdpi', 'xxhdpi', 'xxxhdpi'])
        'android/app/src/main/res/mipmap-$d/ic_launcher.png': _Shape.rounded,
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
      BrandMarkPainter(
        fullBleed: shape != _Shape.rounded,
        content: shape == _Shape.maskable ? 0.8 : 1,
      ).paint(Canvas(recorder), Size.square(width.toDouble()));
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
