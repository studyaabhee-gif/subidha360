import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../core/extensions/context_extensions.dart';
import '../../../core/l10n/tr.dart';
import '../../../core/realtime/realtime.dart';
import '../../../core/motion/motion.dart';
import '../../../core/theme/app_theme.dart';
import '../../home/presentation/dashboard_widgets.dart' show initials;
import '../data/chat_repository.dart';
import '../domain/chat_models.dart';
import '../providers/chat_providers.dart';
import 'chat_text.dart';

part 'call.g.dart';

/// Where the root navigator lives, so a call can open over any screen.
final rootNavigatorKey = GlobalKey<NavigatorState>();

enum CallPhase { calling, ringing, incoming, connecting, active, ended }

/// One voice call between the two people in a chat. The phones talk to each
/// other directly over WebRTC; the server only passes on the set-up messages,
/// so it never hears the call and neither side sees the other's number.
class CallSession extends ChangeNotifier {
  CallSession({
    required this.live,
    required this.conversationId,
    required this.callId,
    required this.peerName,
    required this.outgoing,
    required this.iceServers,
    required this.onFinished,
    this.remoteOffer,
  }) : phase = outgoing ? CallPhase.calling : CallPhase.incoming;

  /// How long a call rings before it counts as missed.
  static const ringFor = Duration(seconds: 45);

  final Realtime live;
  final String conversationId;
  final String callId;
  final String peerName;
  final bool outgoing;
  final List<IceServer> iceServers;
  final Map<String, dynamic>? remoteOffer;

  /// Called once when the call ends, with how it went, for the call log.
  final void Function(CallSession session, ChatCall outcome) onFinished;

  CallPhase phase;
  var muted = false;
  var speaker = false;
  DateTime? startedAt;
  String? endNote;
  RTCPeerConnection? _pc;
  MediaStream? _local;
  final renderer = RTCVideoRenderer();
  final _pendingIce = <RTCIceCandidate>[];
  var _remoteSet = false;
  var _finished = false;
  Timer? _ringTimer;

  Duration get elapsed =>
      startedAt == null ? Duration.zero : DateTime.now().difference(startedAt!);

  void _signal(String action, [Map<String, dynamic> extra = const {}]) {
    live.send({
      'type': 'call',
      'conv': conversationId,
      'data': {'action': action, 'call_id': callId, ...extra},
    });
  }

  void _setPhase(CallPhase next) {
    phase = next;
    notifyListeners();
  }

  Future<void> _prepare() async {
    await renderer.initialize();
    _local = await navigator.mediaDevices.getUserMedia({
      'audio': {'echoCancellation': true, 'noiseSuppression': true},
      'video': false,
    });
    final pc = await createPeerConnection({
      'iceServers': [
        for (final s in iceServers)
          {
            'urls': s.urls,
            'username': ?s.username,
            'credential': ?s.credential,
          },
      ],
      'sdpSemantics': 'unified-plan',
    });
    _pc = pc;
    for (final track in _local!.getTracks()) {
      await pc.addTrack(track, _local!);
    }
    pc.onIceCandidate = (c) {
      if (c.candidate == null) return;
      _signal('ice', {
        'candidate': {
          'candidate': c.candidate,
          'sdpMid': c.sdpMid,
          'sdpMLineIndex': c.sdpMLineIndex,
        },
      });
    };
    pc.onTrack = (event) {
      if (event.streams.isNotEmpty) renderer.srcObject = event.streams.first;
    };
    pc.onConnectionState = (state) {
      switch (state) {
        case RTCPeerConnectionState.RTCPeerConnectionStateConnected:
          if (phase != CallPhase.active) {
            startedAt = DateTime.now();
            _setPhase(CallPhase.active);
          }
        case RTCPeerConnectionState.RTCPeerConnectionStateFailed:
          _finish(note: tr('The connection was lost.'));
        default:
      }
    };
  }

  /// Rings the other person.
  Future<void> start() async {
    try {
      await _prepare();
      final offer = await _pc!.createOffer({'offerToReceiveAudio': true});
      await _pc!.setLocalDescription(offer);
      _signal('offer', {
        'sdp': {'type': offer.type, 'sdp': offer.sdp},
      });
      _ringTimer = Timer(ringFor, () {
        if (phase == CallPhase.calling || phase == CallPhase.ringing) {
          _signal('end');
          _finish(note: tr('No answer'));
        }
      });
    } catch (_) {
      _finish(note: tr('Allow the microphone to make calls.'));
    }
  }

  /// Answers an incoming call.
  Future<void> accept() async {
    final offer = remoteOffer;
    if (offer == null) return;
    _ringTimer?.cancel();
    _setPhase(CallPhase.connecting);
    try {
      await _prepare();
      await _pc!.setRemoteDescription(
        RTCSessionDescription(
          offer['sdp'] as String?,
          offer['type'] as String?,
        ),
      );
      await _flushIce();
      final answer = await _pc!.createAnswer();
      await _pc!.setLocalDescription(answer);
      _signal('answer', {
        'sdp': {'type': answer.type, 'sdp': answer.sdp},
      });
    } catch (_) {
      _signal('end');
      _finish(note: tr('Allow the microphone to take calls.'));
    }
  }

  void decline() {
    _signal('decline');
    _finish(note: tr('Declined'));
  }

  void hangUp() {
    _signal('end');
    _finish();
  }

  /// Handles a set-up message from the other phone.
  Future<void> handle(Map<String, dynamic> data) async {
    switch (data['action']) {
      case 'ringing':
        if (phase == CallPhase.calling) _setPhase(CallPhase.ringing);
      case 'answer':
        _ringTimer?.cancel();
        _setPhase(CallPhase.connecting);
        final sdp = data['sdp'] as Map<String, dynamic>?;
        if (sdp == null) return;
        await _pc?.setRemoteDescription(
          RTCSessionDescription(sdp['sdp'] as String?, sdp['type'] as String?),
        );
        await _flushIce();
      case 'ice':
        final c = data['candidate'] as Map<String, dynamic>?;
        if (c == null) return;
        final candidate = RTCIceCandidate(
          c['candidate'] as String?,
          c['sdpMid'] as String?,
          (c['sdpMLineIndex'] as num?)?.toInt(),
        );
        if (_remoteSet && _pc != null) {
          await _pc!.addCandidate(candidate);
        } else {
          _pendingIce.add(candidate);
        }
      case 'decline':
        _finish(note: tr('{0} declined the call', [peerName]), declined: true);
      case 'busy':
        _finish(note: tr('{0} is on another call', [peerName]));
      case 'end':
        _finish(note: phase == CallPhase.active ? null : tr('Call ended'));
    }
  }

  Future<void> _flushIce() async {
    _remoteSet = true;
    for (final c in _pendingIce) {
      await _pc?.addCandidate(c);
    }
    _pendingIce.clear();
  }

  void toggleMute() {
    muted = !muted;
    for (final t in _local?.getAudioTracks() ?? <MediaStreamTrack>[]) {
      t.enabled = !muted;
    }
    notifyListeners();
  }

  Future<void> toggleSpeaker() async {
    speaker = !speaker;
    if (!kIsWeb) await Helper.setSpeakerphoneOn(speaker);
    notifyListeners();
  }

  void _finish({String? note, bool declined = false}) {
    if (_finished) return;
    _finished = true;
    _ringTimer?.cancel();
    final answered = startedAt != null;
    endNote = note;
    final call = ChatCall(
      durationS: answered ? elapsed.inSeconds : 0,
      outcome: answered
          ? 'answered'
          : declined
          ? 'declined'
          : 'missed',
    );
    phase = CallPhase.ended;
    notifyListeners();
    _release();
    onFinished(this, call);
  }

  Future<void> _release() async {
    for (final t in _local?.getTracks() ?? <MediaStreamTrack>[]) {
      await t.stop();
    }
    await _local?.dispose();
    await _pc?.close();
    renderer.srcObject = null;
    await renderer.dispose();
  }

  /// Gives up on an incoming call nobody answers.
  void ringTimeoutForIncoming() {
    _ringTimer = Timer(ringFor, () {
      if (phase == CallPhase.incoming) _finish(note: tr('Missed call'));
    });
  }
}

/// Watches for incoming calls and keeps track of the one in progress.
@Riverpod(keepAlive: true)
class CallManager extends _$CallManager {
  StreamSubscription<RealtimeEvent>? _subscription;

  @override
  CallSession? build() {
    final live = ref.watch(realtimeProvider);
    _subscription = live.events.listen(_onEvent);
    ref.onDispose(() => _subscription?.cancel());
    return null;
  }

  Future<void> _onEvent(RealtimeEvent event) async {
    if (event.type != 'call') return;
    final data = event.data;
    final current = state;
    if (current != null && current.callId == data['call_id']) {
      await current.handle(data);
      return;
    }
    if (data['action'] != 'offer') return;
    final live = ref.read(realtimeProvider);
    final convId = data['conv_id'] as String;
    if (current != null && current.phase != CallPhase.ended) {
      live.send({
        'type': 'call',
        'conv': convId,
        'data': {'action': 'busy', 'call_id': data['call_id']},
      });
      return;
    }
    final settings = await ref.read(chatSettingsProvider.future);
    String name;
    try {
      final c = await ref.read(chatRepositoryProvider).conversation(convId);
      name = chatName(c);
    } catch (_) {
      name = tr('Someone');
    }
    final session = CallSession(
      live: live,
      conversationId: convId,
      callId: data['call_id'] as String,
      peerName: name,
      outgoing: false,
      iceServers: settings.iceServers,
      remoteOffer: data['sdp'] as Map<String, dynamic>?,
      onFinished: _ended,
    )..ringTimeoutForIncoming();
    state = session;
    live.send({
      'type': 'call',
      'conv': convId,
      'data': {'action': 'ringing', 'call_id': session.callId},
    });
    HapticFeedback.heavyImpact();
    rootNavigatorKey.currentState?.push(_callRoute(session));
  }

  /// Starts a call to the other person in a chat.
  Future<CallSession?> call(Conversation c) async {
    if (state != null && state!.phase != CallPhase.ended) return null;
    final settings = await ref.read(chatSettingsProvider.future);
    final session = CallSession(
      live: ref.read(realtimeProvider),
      conversationId: c.id,
      callId: newClientId(),
      peerName: chatName(c),
      outgoing: true,
      iceServers: settings.iceServers,
      onFinished: _ended,
    );
    state = session;
    unawaited(session.start());
    return session;
  }

  void _ended(CallSession session, ChatCall outcome) {
    // The caller's phone writes the call into the chat, once.
    if (session.outgoing) {
      ref
          .read(chatRepositoryProvider)
          .send(
            session.conversationId,
            kind: MessageKind.call,
            call: outcome,
            clientId: session.callId,
          )
          .ignore();
    }
    Future<void>.delayed(const Duration(seconds: 2), () {
      if (state == session) state = null;
    });
  }
}

Route<void> _callRoute(CallSession session) => MaterialPageRoute<void>(
  fullscreenDialog: true,
  builder: (_) => CallScreen(session: session),
);

/// Calls the other person in a chat, if the live connection is up.
Future<void> startCall(
  BuildContext context,
  WidgetRef ref,
  Conversation c,
) async {
  if (!ref.read(realtimeProvider).connected.value) {
    context.showMessage(
      tr('Calls need an internet connection. Try again in a moment.'),
    );
    return;
  }
  final session = await ref.read(callManagerProvider.notifier).call(c);
  if (session == null) {
    if (context.mounted) context.showMessage(tr('You are already on a call.'));
    return;
  }
  if (context.mounted) await Navigator.of(context).push(_callRoute(session));
}

class CallScreen extends StatefulWidget {
  const CallScreen({required this.session, super.key});

  final CallSession session;

  @override
  State<CallScreen> createState() => _CallScreenState();
}

class _CallScreenState extends State<CallScreen> {
  Timer? _clock;
  Timer? _close;

  @override
  void initState() {
    super.initState();
    widget.session.addListener(_changed);
    _clock = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  void _changed() {
    if (!mounted) return;
    setState(() {});
    if (widget.session.phase == CallPhase.ended && _close == null) {
      _close = Timer(const Duration(milliseconds: 1500), () {
        if (mounted) Navigator.of(context).maybePop();
      });
    }
  }

  @override
  void dispose() {
    widget.session.removeListener(_changed);
    _clock?.cancel();
    _close?.cancel();
    super.dispose();
  }

  String _status() {
    final s = widget.session;
    return switch (s.phase) {
      CallPhase.calling => tr('Calling…'),
      CallPhase.ringing => tr('Ringing…'),
      CallPhase.incoming => tr('Incoming call'),
      CallPhase.connecting => tr('Connecting…'),
      CallPhase.active => durationLabel(s.elapsed.inMilliseconds),
      CallPhase.ended => s.endNote ?? tr('Call ended'),
    };
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.session;
    const light = Colors.white;
    return PopScope(
      canPop: s.phase == CallPhase.ended,
      child: Scaffold(
        backgroundColor: const Color(0xFF111220),
        // A soft glow of brand indigo behind the photo, fading into night.
        body: DecoratedBox(
          decoration: const BoxDecoration(
            gradient: RadialGradient(
              center: Alignment(0, -0.35),
              radius: 1.1,
              colors: [Color(0xFF3B3D8F), Color(0xFF221C44), Color(0xFF0E0F1C)],
              stops: [0, 0.45, 1],
            ),
          ),
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(AppTheme.gapXl),
              child: Column(
                children: [
                  const Spacer(),
                  // Rings spread from the photo while the call is reaching
                  // someone, and stop once it connects.
                  Builder(
                    builder: (context) {
                      final avatar = CircleAvatar(
                        radius: 48,
                        backgroundColor: context.colors.primary,
                        foregroundColor: context.colors.onPrimary,
                        child: Text(
                          initials(s.peerName),
                          style: context.text.headlineMedium!.copyWith(
                            color: light,
                          ),
                        ),
                      );
                      final reaching = switch (s.phase) {
                        CallPhase.calling ||
                        CallPhase.ringing ||
                        CallPhase.incoming ||
                        CallPhase.connecting => true,
                        _ => false,
                      };
                      return SizedBox.square(
                        dimension: 200,
                        child: Center(
                          child: reaching
                              ? PulseRing(
                                  color: const Color(0xFFB7B0F2),
                                  size: 96,
                                  rings: 3,
                                  child: avatar,
                                )
                              : avatar,
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: AppTheme.gapLg),
                  Text(
                    s.peerName,
                    style: context.text.headlineSmall!.copyWith(color: light),
                  ),
                  const SizedBox(height: AppTheme.gapSm),
                  Text(
                    _status(),
                    style: context.text.titleMedium!.copyWith(
                      color: light.withValues(alpha: 0.75),
                    ),
                  ),
                  const SizedBox(height: AppTheme.gapSm),
                  Text(
                    tr(
                      'Calls go through Subidha360. Neither of you sees the other’s number.',
                    ),
                    textAlign: TextAlign.center,
                    style: context.text.bodySmall!.copyWith(
                      color: light.withValues(alpha: 0.6),
                    ),
                  ),
                  // Plays the other person's voice in browsers.
                  if (kIsWeb)
                    SizedBox(
                      width: 1,
                      height: 1,
                      child: RTCVideoView(s.renderer),
                    ),
                  const Spacer(),
                  if (s.phase == CallPhase.incoming)
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        _RoundButton(
                          icon: Icons.call_end_rounded,
                          label: tr('Decline'),
                          color: const Color(0xFFD93025),
                          onPressed: s.decline,
                        ),
                        _RoundButton(
                          icon: Icons.call_rounded,
                          label: tr('Answer'),
                          color: const Color(0xFF1E8E3E),
                          onPressed: s.accept,
                        ),
                      ],
                    )
                  else if (s.phase != CallPhase.ended)
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        _RoundButton(
                          icon: s.muted
                              ? Icons.mic_off_rounded
                              : Icons.mic_rounded,
                          label: s.muted ? tr('Unmute') : tr('Mute'),
                          color: Colors.white24,
                          onPressed: s.toggleMute,
                        ),
                        _RoundButton(
                          icon: Icons.call_end_rounded,
                          label: tr('End'),
                          color: const Color(0xFFD93025),
                          onPressed: s.hangUp,
                        ),
                        if (!kIsWeb)
                          _RoundButton(
                            icon: s.speaker
                                ? Icons.volume_up_rounded
                                : Icons.hearing_rounded,
                            label: tr('Speaker'),
                            color: s.speaker ? Colors.white54 : Colors.white24,
                            onPressed: s.toggleSpeaker,
                          ),
                      ],
                    ),
                  const SizedBox(height: AppTheme.gapXl),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RoundButton extends StatelessWidget {
  const _RoundButton({
    required this.icon,
    required this.label,
    required this.color,
    required this.onPressed,
  });

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          tooltip: label,
          onPressed: onPressed,
          style: IconButton.styleFrom(
            backgroundColor: color,
            foregroundColor: Colors.white,
            fixedSize: const Size(68, 68),
          ),
          icon: Icon(icon, size: 30),
        ),
        const SizedBox(height: AppTheme.gapSm),
        Text(
          label,
          style: context.text.labelMedium!.copyWith(color: Colors.white),
        ),
      ],
    );
  }
}
