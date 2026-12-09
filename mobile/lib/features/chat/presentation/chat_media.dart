import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';
import 'package:record/record.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/extensions/context_extensions.dart';
import '../../../core/l10n/tr.dart';
import '../../../core/theme/app_theme.dart';
import '../../jobs/presentation/job_map.dart';
import '../data/chat_repository.dart';
import '../domain/chat_models.dart';
import 'chat_text.dart';

part 'chat_media.g.dart';

/// A photo or voice note from a chat. Kept for a few minutes after the last
/// screen showing it closes, so scrolling back and forth does not reload it.
@riverpod
Future<Uint8List> chatFile(Ref ref, String convId, String fileId) async {
  final link = ref.keepAlive();
  Timer? release;
  ref.onCancel(() => release = Timer(const Duration(minutes: 5), link.close));
  ref.onResume(() => release?.cancel());
  ref.onDispose(() => release?.cancel());
  return ref.watch(chatRepositoryProvider).file(convId, fileId);
}

/// The bytes of a message's file: from this phone while it is being sent,
/// otherwise from the server.
AsyncValue<Uint8List> messageBytes(WidgetRef ref, ChatMessage m) {
  final local = m.localBytes;
  if (local != null) return AsyncData(Uint8List.fromList(local));
  final attachment = m.attachment;
  if (attachment == null || attachment.id.isEmpty) return const AsyncLoading();
  return ref.watch(chatFileProvider(m.convId, attachment.id));
}

class ChatPhoto extends ConsumerWidget {
  const ChatPhoto({required this.message, super.key});

  final ChatMessage message;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bytes = messageBytes(ref, message);
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppTheme.radiusMd),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxHeight: 280, minWidth: 200),
        child: switch (bytes) {
          AsyncData(:final value) => GestureDetector(
            onTap: () => _open(context, value),
            child: Image.memory(
              value,
              fit: BoxFit.cover,
              gaplessPlayback: true,
            ),
          ),
          AsyncError() => SizedBox(
            height: 120,
            child: Center(
              child: Icon(
                Icons.broken_image_outlined,
                color: context.palette.muted,
              ),
            ),
          ),
          _ => const SizedBox(
            height: 160,
            child: Center(child: CircularProgressIndicator()),
          ),
        },
      ),
    );
  }

  void _open(BuildContext context, Uint8List bytes) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (_) => Scaffold(
          backgroundColor: Colors.black,
          appBar: AppBar(
            backgroundColor: Colors.black,
            foregroundColor: Colors.white,
          ),
          body: Center(
            child: InteractiveViewer(
              maxScale: 5,
              child: Image.memory(bytes, fit: BoxFit.contain),
            ),
          ),
        ),
      ),
    );
  }
}

/// Plays a voice note.
class VoiceNote extends ConsumerStatefulWidget {
  const VoiceNote({required this.message, required this.color, super.key});

  final ChatMessage message;
  final Color color;

  @override
  ConsumerState<VoiceNote> createState() => _VoiceNoteState();
}

class _VoiceNoteState extends ConsumerState<VoiceNote> {
  AudioPlayer? _player;

  Uint8List? _peaksFor;
  List<double>? _peaksCache;

  /// The note's loudness in bars, worked out once from its samples.
  List<double>? _peaks(Uint8List data) {
    if (!identical(data, _peaksFor)) {
      _peaksFor = data;
      _peaksCache = wavePeaks(data, 30);
    }
    return _peaksCache;
  }

  var _playing = false;
  var _position = Duration.zero;
  final _subscriptions = <StreamSubscription<dynamic>>[];

  @override
  void dispose() {
    for (final s in _subscriptions) {
      s.cancel();
    }
    _player?.dispose();
    super.dispose();
  }

  Future<void> _toggle(Uint8List bytes) async {
    var player = _player;
    if (player == null) {
      player = _player = AudioPlayer();
      _subscriptions
        ..add(
          player.onPositionChanged.listen((p) {
            if (mounted) setState(() => _position = p);
          }),
        )
        ..add(
          player.onPlayerComplete.listen((_) {
            if (mounted) {
              setState(() {
                _playing = false;
                _position = Duration.zero;
              });
            }
          }),
        );
    }
    try {
      if (_playing) {
        await player.pause();
        setState(() => _playing = false);
      } else {
        if (_position == Duration.zero) {
          await player.play(
            BytesSource(bytes, mimeType: widget.message.attachment?.type),
          );
        } else {
          await player.resume();
        }
        setState(() => _playing = true);
      }
    } catch (_) {
      if (mounted) {
        context.showMessage(tr("This voice message can't be played."));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final total = widget.message.attachment?.durationMs ?? 0;
    final bytes = messageBytes(ref, widget.message);
    final progress = total == 0
        ? 0.0
        : (_position.inMilliseconds / total).clamp(0.0, 1.0);
    // On a blue bubble the button is white; on a white bubble, blue.
    final onBlue = widget.color.computeLuminance() > 0.5;
    final button = onBlue ? Colors.white : context.colors.primary;
    final glyph = onBlue ? context.colors.primary : Colors.white;
    return SizedBox(
      width: 210,
      child: Row(
        children: [
          SizedBox.square(
            dimension: 38,
            child: IconButton.filled(
              tooltip: _playing ? tr('Pause') : tr('Play'),
              padding: EdgeInsets.zero,
              style: IconButton.styleFrom(
                backgroundColor: button,
                foregroundColor: glyph,
              ),
              onPressed: bytes.hasValue ? () => _toggle(bytes.value!) : null,
              icon: bytes.isLoading
                  ? SizedBox.square(
                      dimension: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: glyph,
                      ),
                    )
                  : Icon(
                      _playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
                      size: 22,
                    ),
            ),
          ),
          const SizedBox(width: AppTheme.gapSm + 2),
          Expanded(
            child: switch (bytes.value) {
              final data? when _peaks(data) != null => SizedBox(
                height: 28,
                child: CustomPaint(
                  painter: _WavePainter(
                    peaks: _peaks(data)!,
                    progress: progress,
                    color: widget.color,
                  ),
                ),
              ),
              _ => LinearProgressIndicator(
                value: progress,
                minHeight: 3,
                color: widget.color,
                backgroundColor: widget.color.withValues(alpha: 0.25),
                borderRadius: BorderRadius.circular(4),
              ),
            },
          ),
          const SizedBox(width: AppTheme.gapSm),
          Text(
            durationLabel(
              _playing || _position > Duration.zero
                  ? _position.inMilliseconds
                  : total,
            ),
            style: context.text.labelSmall!.copyWith(color: widget.color),
          ),
        ],
      ),
    );
  }
}

/// A small map with the shared spot, opening directions on tap.
class LocationCard extends StatelessWidget {
  const LocationCard({required this.point, required this.color, super.key});

  final ChatPoint point;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final at = LatLng(point.lat, point.lng);
    return SizedBox(
      width: 240,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(AppTheme.radiusMd),
            child: SizedBox(
              height: 130,
              child: IgnorePointer(
                child: FlutterMap(
                  options: MapOptions(
                    initialCenter: at,
                    initialZoom: 16,
                    interactionOptions: const InteractionOptions(
                      flags: InteractiveFlag.none,
                    ),
                  ),
                  children: [
                    const MapTiles(),
                    MarkerLayer(
                      markers: [
                        Marker(
                          point: at,
                          width: 40,
                          height: 40,
                          alignment: Alignment.topCenter,
                          child: Icon(
                            Icons.location_pin,
                            size: 40,
                            color: context.colors.error,
                          ),
                        ),
                      ],
                    ),
                    const MapCredit(),
                  ],
                ),
              ),
            ),
          ),
          InkWell(
            borderRadius: BorderRadius.circular(AppTheme.radiusSm),
            onTap: () => launchUrl(
              Uri.parse(
                'https://www.google.com/maps/dir/?api=1'
                '&destination=${point.lat},${point.lng}',
              ),
              mode: LaunchMode.externalApplication,
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(8, 10, 8, 2),
              child: Row(
                children: [
                  Icon(Icons.place_outlined, size: 18, color: color),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      tr('Location'),
                      style: context.text.titleSmall!.copyWith(color: color),
                    ),
                  ),
                  Text(
                    tr('Get directions'),
                    style: context.text.labelMedium!.copyWith(
                      color: color,
                      decoration: TextDecoration.underline,
                      decorationColor: color,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Records a voice note as 16 kHz mono WAV, which every phone and browser
/// can play and which keeps two minutes under 4 MB.
class VoiceRecorder {
  static const rate = 16000;
  static const _standardRates = [
    8000,
    11025,
    16000,
    22050,
    24000,
    32000,
    44100,
    48000,
  ];

  final _recorder = AudioRecorder();
  final _pcm = BytesBuilder(copy: false);
  StreamSubscription<Uint8List>? _subscription;
  DateTime? _started;

  Duration get elapsed =>
      _started == null ? Duration.zero : DateTime.now().difference(_started!);

  /// False when the microphone is not allowed.
  Future<bool> start() async {
    if (!await _recorder.hasPermission()) return false;
    final stream = await _recorder.startStream(
      const RecordConfig(
        encoder: AudioEncoder.pcm16bits,
        sampleRate: rate,
        numChannels: 1,
        echoCancel: true,
        noiseSuppress: true,
      ),
    );
    _pcm.clear();
    _subscription = stream.listen(_pcm.add);
    _started = DateTime.now();
    return true;
  }

  /// The recording and its length, or null if it was too short to keep.
  Future<(Uint8List, int)?> stop() async {
    final took = elapsed;
    await _recorder.stop();
    await _subscription?.cancel();
    _subscription = null;
    _started = null;
    final pcm = _pcm.takeBytes();
    if (pcm.length < 2 || took < const Duration(milliseconds: 600)) {
      return null;
    }
    // Some browsers record at their own rate whatever was asked. Working it
    // out from the length keeps the voice from playing too fast or slow.
    final samples = pcm.length ~/ 2;
    final measured = samples / (took.inMilliseconds / 1000);
    var channels = 1;
    var actual = _nearest(measured);
    if ((measured - actual).abs() / actual > 0.15 && measured > 60000) {
      channels = 2;
      actual = _nearest(measured / 2);
    }
    final mono = _toMono16k(pcm, actual, channels);
    final ms = (mono.length ~/ 2) * 1000 ~/ rate;
    return (wav(mono, rate), ms);
  }

  Future<void> cancel() async {
    await _recorder.stop();
    await _subscription?.cancel();
    _subscription = null;
    _started = null;
    _pcm.clear();
  }

  Future<void> dispose() => _recorder.dispose();

  static int _nearest(double measured) => _standardRates.reduce(
    (a, b) => (a - measured).abs() <= (b - measured).abs() ? a : b,
  );

  static Uint8List _toMono16k(Uint8List pcm, int fromRate, int channels) {
    final input = ByteData.sublistView(pcm);
    final frames = pcm.length ~/ (2 * channels);
    if (fromRate == rate && channels == 1) return pcm;
    final outFrames = (frames * rate / fromRate).floor();
    final out = ByteData(outFrames * 2);
    for (var i = 0; i < outFrames; i++) {
      final src = i * fromRate / rate;
      final j = src.floor().clamp(0, frames - 1);
      final k = (j + 1).clamp(0, frames - 1);
      final t = src - j;
      double sample(int frame) {
        var sum = 0;
        for (var c = 0; c < channels; c++) {
          sum += input.getInt16((frame * channels + c) * 2, Endian.little);
        }
        return sum / channels;
      }

      final v = sample(j) * (1 - t) + sample(k) * t;
      out.setInt16(i * 2, v.round().clamp(-32768, 32767), Endian.little);
    }
    return out.buffer.asUint8List();
  }
}

/// Wraps 16-bit mono PCM in a WAV header.
Uint8List wav(Uint8List pcm, int sampleRate) {
  final header = ByteData(44);
  void ascii(int at, String s) {
    for (var i = 0; i < s.length; i++) {
      header.setUint8(at + i, s.codeUnitAt(i));
    }
  }

  ascii(0, 'RIFF');
  header.setUint32(4, 36 + pcm.length, Endian.little);
  ascii(8, 'WAVE');
  ascii(12, 'fmt ');
  header.setUint32(16, 16, Endian.little);
  header.setUint16(20, 1, Endian.little);
  header.setUint16(22, 1, Endian.little);
  header.setUint32(24, sampleRate, Endian.little);
  header.setUint32(28, sampleRate * 2, Endian.little);
  header.setUint16(32, 2, Endian.little);
  header.setUint16(34, 16, Endian.little);
  ascii(36, 'data');
  header.setUint32(40, pcm.length, Endian.little);
  return (BytesBuilder(copy: false)
        ..add(header.buffer.asUint8List())
        ..add(pcm))
      .takeBytes();
}

/// Loudness of a 16-bit PCM WAV in [bars] equal slices, each 0 to 1, scaled
/// so the loudest bar is full height. Null for anything that is not such a
/// WAV, so other formats fall back to a plain progress line.
List<double>? wavePeaks(Uint8List bytes, int bars) {
  if (bytes.length < 44 || bars <= 0) return null;
  String tag(int at) => String.fromCharCodes(bytes.sublist(at, at + 4));
  if (tag(0) != 'RIFF' || tag(8) != 'WAVE') return null;
  final view = ByteData.sublistView(bytes);
  var bits = 0;
  var at = 12;
  while (at + 8 <= bytes.length) {
    final id = tag(at);
    final size = view.getUint32(at + 4, Endian.little);
    final body = at + 8;
    if (id == 'fmt ' && body + 16 <= bytes.length) {
      bits = view.getUint16(body + 14, Endian.little);
    } else if (id == 'data') {
      if (bits != 16) return null;
      final end = math.min(body + size, bytes.length);
      final count = (end - body) ~/ 2;
      if (count < bars) return null;
      final per = count ~/ bars;
      final out = List<double>.filled(bars, 0);
      for (var b = 0; b < bars; b++) {
        var sum = 0.0;
        // Every fourth sample is plenty for the shape, and four times faster.
        var n = 0;
        for (var i = b * per; i < (b + 1) * per; i += 4) {
          final s = view.getInt16(body + i * 2, Endian.little) / 32768;
          sum += s * s;
          n++;
        }
        out[b] = n == 0 ? 0 : math.sqrt(sum / n);
      }
      final top = out.reduce(math.max);
      if (top <= 0) return List.filled(bars, 0.1);
      return [for (final v in out) (v / top).clamp(0.1, 1.0)];
    }
    at = body + size + (size.isOdd ? 1 : 0);
  }
  return null;
}

/// Bars for a voice note; those already played are drawn solid.
class _WavePainter extends CustomPainter {
  _WavePainter({
    required this.peaks,
    required this.progress,
    required this.color,
  });

  final List<double> peaks;
  final double progress;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final gap = size.width / peaks.length;
    final width = math.max(1.5, gap * 0.55);
    final played = Paint()
      ..color = color
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round;
    final ahead = Paint()
      ..color = color.withValues(alpha: 0.35)
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round;
    final mid = size.height / 2;
    for (var i = 0; i < peaks.length; i++) {
      final x = gap * (i + 0.5);
      final h = math.max(2.0, peaks[i] * (size.height - width));
      canvas.drawLine(
        Offset(x, mid - h / 2),
        Offset(x, mid + h / 2),
        (i + 0.5) / peaks.length <= progress ? played : ahead,
      );
    }
  }

  @override
  bool shouldRepaint(_WavePainter old) =>
      old.progress != progress || old.peaks != peaks || old.color != color;
}
