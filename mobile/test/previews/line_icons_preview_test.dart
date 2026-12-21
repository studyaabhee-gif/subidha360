import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:subidha360/core/widgets/line_icon.dart';

import '../support/line_icons_all.dart';

/// Draws every line icon at rest, part way through its motion and active,
/// into test/previews/out/icons, so the Flutter drawing can be compared with
/// the design file's own renders (design/subidha_icons/tools/compare_flutter.sh).
void main() {
  // Like the other previews, this only runs when asked: PREVIEW=1.
  final skip = Platform.environment['PREVIEW'] != '1';
  testWidgets('line icons render', skip: skip, (tester) async {
    final out = Directory('test/previews/out/icons')
      ..createSync(recursive: true);
    await tester.runAsync(() async {
      for (final icon in allLineIcons) {
        for (final (label, frame, active) in const <(String, double?, double)>[
          ('1idle', null, 0.0),
          ('2mid', 9.0, 0.0),
          ('3active', null, 1.0),
        ]) {
          final image = await renderLineIcon(
            icon,
            size: 96,
            color: const Color(0xFF16181B),
            accent: const Color(0xFF0B6B66),
            background: const Color(0xFFFFFFFF),
            frame: frame,
            active: active,
          );
          final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
          File('${out.path}/${icon.name}_$label.png')
              .writeAsBytesSync(bytes!.buffer.asUint8List());
        }
      }
    });
    expect(out.listSync().length, allLineIcons.length * 3);
  });
}
