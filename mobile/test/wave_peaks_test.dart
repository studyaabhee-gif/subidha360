import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:subidha360/features/chat/presentation/chat_media.dart';

/// A 16-bit mono WAV whose loudness rises from silence to full.
Uint8List _rampWav(int samples) {
  final data = ByteData(samples * 2);
  for (var i = 0; i < samples; i++) {
    final loud = i / samples;
    data.setInt16(
      i * 2,
      (math.sin(i * 0.3) * loud * 30000).round(),
      Endian.little,
    );
  }
  final h = ByteData(44);
  void tag(int at, String s) {
    for (var i = 0; i < 4; i++) {
      h.setUint8(at + i, s.codeUnitAt(i));
    }
  }

  tag(0, 'RIFF');
  h.setUint32(4, 36 + samples * 2, Endian.little);
  tag(8, 'WAVE');
  tag(12, 'fmt ');
  h.setUint32(16, 16, Endian.little);
  h.setUint16(20, 1, Endian.little);
  h.setUint16(22, 1, Endian.little);
  h.setUint32(24, 16000, Endian.little);
  h.setUint32(28, 32000, Endian.little);
  h.setUint16(32, 2, Endian.little);
  h.setUint16(34, 16, Endian.little);
  tag(36, 'data');
  h.setUint32(40, samples * 2, Endian.little);
  return Uint8List.fromList([
    ...h.buffer.asUint8List(),
    ...data.buffer.asUint8List(),
  ]);
}

void main() {
  test('voice note bars follow the loudness of the recording', () {
    final peaks = wavePeaks(_rampWav(16000), 10)!;
    expect(peaks, hasLength(10));
    expect(peaks.last, 1.0);
    expect(peaks.first, lessThan(peaks.last));
    for (final p in peaks) {
      expect(p, inInclusiveRange(0.1, 1.0));
    }
  });

  test('anything that is not a 16-bit WAV gets no bars', () {
    expect(wavePeaks(Uint8List.fromList(List.filled(100, 7)), 10), isNull);
    expect(wavePeaks(Uint8List(10), 10), isNull);
  });
}
