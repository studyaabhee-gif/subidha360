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
import '../ringing.dart';
import 'chat_text.dart';

part 'call.g.dart';

/// Where the root navigator lives, so a call can open over any screen.
final rootNavigatorKey = GlobalKey<NavigatorState>();

enum CallPhase { calling, ringing, incoming, connecting, active, ended }

/// One call between the two people in a chat, by voice or with video. The
/// phones talk to each other directly over WebRTC; the server only passes on
/// the set-up messages, so it never hears or sees the call and neither side
/// sees the other's number.
///
/// Every call carries a video channel, with each camera off until its owner
/// turns it on, so either side can show something mid-call without setting
/// the call up again.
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
    this.video = false,
  }) : phase = outgoing ? CallPhase.calling : CallPhase.incoming,
       peerCamera = !outgoing && video;

  /// How long a call rings before it counts as missed.
  static const ringFor = ringDuration;

  final Realtime live;
  final String conversationId;
  final String callId;
  final String peerName;
  final bool outgoing;
  final List<IceServer> iceServers;
  final Map<String, dynamic>? remoteOffer;

  /// Started as a video call: the caller's camera is on from the start.
  final bool video;

  /// Called once when the call ends, with how it went, for the call log.
  final void Function(CallSession session, ChatCall outcome) onFinished;

  CallPhase phase;
  var muted = false;
  var speaker = false;

  /// Whether this phone's camera is on, and the other person's.
  var camera = false;
  var peerCamera = false;

  /// False when the other app is too old for video.
  var canVideo = true;

  /// Which camera is in use on a phone: the front one to start with.
  var frontCamera = true;
  DateTime? startedAt;
  String? endNote;
  RTCPeerConnection? _pc;
  MediaStream? _local;

  /// Plays the other person's voice in browsers.
  final renderer = RTCVideoRenderer();

  /// The other person's camera, and this phone's own picture.
  final peerVideo = RTCVideoRenderer();
  final selfVideo = RTCVideoRenderer();
  MediaStream? _camera;
  MediaStream? _peerVideoStream;
  RTCRtpTransceiver? _videoChannel;
  final _pendingIce = <RTCIceCandidate>[];

  /// Candidates already sent, to send again with the offer for a phone that
  /// was closed when the call started.
  final _sentIce = <Map<String, dynamic>>[];
  var _remoteSet = false;
  var _finished = false;
  var _rendererReady = false;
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
    await peerVideo.initialize();
    await selfVideo.initialize();
    _rendererReady = true;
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
      final candidate = {
        'candidate': c.candidate,
        'sdpMid': c.sdpMid,
        'sdpMLineIndex': c.sdpMLineIndex,
      };
      _sentIce.add(candidate);
      _signal('ice', {'candidate': candidate});
    };
    pc.onTrack = (event) async {
      if (event.track.kind == 'video') {
        // A stream of its own, so browsers do not play the voice twice.
        final stream = _peerVideoStream ??= await createLocalMediaStream(
          'peer-video',
        );
        await stream.addTrack(event.track);
        peerVideo.srcObject = stream;
        notifyListeners();
        return;
      }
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
      _videoChannel = await _pc!.addTransceiver(
        kind: RTCRtpMediaType.RTCRtpMediaTypeVideo,
        init: RTCRtpTransceiverInit(direction: TransceiverDirection.SendRecv),
      );
      if (video) await _cameraOn(announce: false);
      final offer = await _pc!.createOffer();
      await _pc!.setLocalDescription(offer);
      _signal('offer', {
        'sdp': {'type': offer.type, 'sdp': offer.sdp},
        'video': video && camera,
      });
      _ringUntil(ringFor);
    } catch (_) {
      _finish(note: tr('Allow the microphone to make calls.'));
    }
  }

  /// Answers an incoming call, with this phone's camera on if [withVideo].
  Future<void> accept({bool withVideo = false}) async {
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
      // The offer's video channel, opened both ways so this camera can join
      // later. An app too old for video sends none.
      for (final t in await _pc!.getTransceivers()) {
        if (t.receiver.track?.kind == 'video') {
          await t.setDirection(TransceiverDirection.SendRecv);
          _videoChannel = t;
          break;
        }
      }
      canVideo = _videoChannel != null;
      final answer = await _pc!.createAnswer();
      await _pc!.setLocalDescription(answer);
      _signal('answer', {
        'sdp': {'type': answer.type, 'sdp': answer.sdp},
      });
      if (withVideo && canVideo) await _cameraOn();
    } catch (_) {
      _signal('end');
      _finish(note: tr('Allow the microphone to take calls.'));
    }
  }

  void decline() {
    _signal('decline');
    _finish(note: tr('Declined'));
  }

  bool get _unanswered =>
      phase == CallPhase.calling || phase == CallPhase.ringing;

  /// Gives up on an unanswered call after [wait].
  void _ringUntil(Duration wait) {
    _ringTimer?.cancel();
    _ringTimer = Timer(wait, () {
      if (!_unanswered) return;
      _signal('cancel');
      _finish(note: tr('No answer'));
    });
  }

  void hangUp() {
    // "cancel" tells a closed phone to stop ringing and show a missed call.
    _signal(outgoing && _unanswered ? 'cancel' : 'end');
    _finish();
  }

  /// Handles a set-up message from the other phone.
  Future<void> handle(Map<String, dynamic> data) async {
    switch (data['action']) {
      case 'ready':
        // The other phone was closed, answered on its call screen, and now
        // needs the call sent again.
        if (!outgoing || !_unanswered) return;
        final offer = await _pc?.getLocalDescription();
        if (offer == null) return;
        _signal('reoffer', {
          'sdp': {'type': offer.type, 'sdp': offer.sdp},
          'video': video && camera,
        });
        for (final candidate in _sentIce) {
          _signal('ice', {'candidate': candidate});
        }
        _setPhase(CallPhase.ringing);
        // Give them time to connect.
        _ringUntil(const Duration(seconds: 30));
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
      case 'camera':
        peerCamera = data['camera'] == true;
        notifyListeners();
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

  /// Turns this phone's camera on or off for the other person.
  Future<void> toggleCamera() => camera ? _cameraOff() : _cameraOn();

  Future<void> _cameraOn({bool announce = true}) async {
    final channel = _videoChannel;
    if (channel == null || camera) return;
    try {
      final stream = await navigator.mediaDevices.getUserMedia({
        'audio': false,
        'video': {
          'facingMode': frontCamera ? 'user' : 'environment',
          'width': {'ideal': 640},
          'height': {'ideal': 480},
        },
      });
      _camera = stream;
      selfVideo.srcObject = stream;
      await channel.sender.replaceTrack(stream.getVideoTracks().first);
    } catch (_) {
      cameraNote = tr('Allow the camera to show video.');
      notifyListeners();
      return;
    }
    camera = true;
    cameraNote = null;
    // A phone held out in front is too far from the ear for the earpiece.
    if (!speaker && !kIsWeb) await toggleSpeaker();
    if (announce) _signal('camera', {'camera': true});
    notifyListeners();
  }

  Future<void> _cameraOff() async {
    if (!camera) return;
    camera = false;
    await _videoChannel?.sender.replaceTrack(null);
    await _stopCamera();
    _signal('camera', {'camera': false});
    notifyListeners();
  }

  Future<void> _stopCamera() async {
    for (final t in _camera?.getTracks() ?? <MediaStreamTrack>[]) {
      await t.stop();
    }
    await _camera?.dispose();
    _camera = null;
    if (_rendererReady) selfVideo.srcObject = null;
  }

  /// Swaps between the front and back camera, to show the problem itself.
  Future<void> switchCamera() async {
    final track = _camera?.getVideoTracks().firstOrNull;
    if (track == null || kIsWeb) return;
    await Helper.switchCamera(track);
    frontCamera = !frontCamera;
    notifyListeners();
  }

  /// Why the camera could not start, if it could not.
  String? cameraNote;

  /// Whether the pictures can be drawn yet.
  bool get videoReady => _rendererReady;

  void _finish({String? note, bool declined = false}) {
    if (_finished) return;
    _finished = true;
    _ringTimer?.cancel();
    final answered = startedAt != null;
    endNote = note;
    final call = ChatCall(
      video: video,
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
    await _stopCamera();
    await _pc?.close();
    // A call declined or cancelled before it started never set this up.
    if (_rendererReady) {
      renderer.srcObject = null;
      peerVideo.srcObject = null;
      await renderer.dispose();
      await peerVideo.dispose();
      await selfVideo.dispose();
    }
    await _peerVideoStream?.dispose();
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
  final _subscriptions = <StreamSubscription<Object?>>[];

  /// A call answered on the phone's own call screen that the app has not
  /// connected yet. Its offer comes again once the caller hears "ready".
  Ring? _answering;
  Timer? _answerTimeout;

  NativeRinger? get _ringer => ref.read(nativeRingerProvider);

  @override
  CallSession? build() {
    final live = ref.watch(realtimeProvider);
    final ringer = ref.watch(nativeRingerProvider);
    _subscriptions.add(live.events.listen(_onEvent));
    if (ringer != null) {
      _subscriptions.add(ringer.actions.listen(_onRingAction));
      unawaited(
        ringer.answeredWhileClosed().then((ring) {
          if (ring != null && ref.mounted) _answerLater(ring);
        }),
      );
    }
    ref.onDispose(() {
      for (final subscription in _subscriptions) {
        subscription.cancel();
      }
      _subscriptions.clear();
      _answerTimeout?.cancel();
    });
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
    final callId = data['call_id'] as String;
    if (current != null && current.phase != CallPhase.ended) {
      live.send({
        'type': 'call',
        'conv': convId,
        'data': {'action': 'busy', 'call_id': callId},
      });
      return;
    }
    // Already answered on the phone's call screen: connect straight away.
    final answered = _answering?.callId == callId;
    if (answered) {
      _answering = null;
      _answerTimeout?.cancel();
    }
    final settings = await ref.read(chatSettingsProvider.future);
    String name;
    try {
      final c = await ref.read(chatRepositoryProvider).conversation(convId);
      name = chatName(c);
    } catch (_) {
      name = tr('Someone');
    }
    // Signing out while this loaded closes this manager.
    if (!ref.mounted) return;
    final session = CallSession(
      live: live,
      conversationId: convId,
      callId: callId,
      peerName: name,
      outgoing: false,
      iceServers: settings.iceServers,
      remoteOffer: data['sdp'] as Map<String, dynamic>?,
      video: data['video'] == true,
      onFinished: _ended,
    );
    state = session;
    // Once the call is answered or over here, the phone's own call screen,
    // if it is showing, has nothing left to do.
    void leftRinging() {
      if (session.phase == CallPhase.incoming) return;
      session.removeListener(leftRinging);
      _ringer?.end(callId);
    }

    session.addListener(leftRinging);
    rootNavigatorKey.currentState?.push(_callRoute(session));
    if (answered) {
      unawaited(session.accept());
      return;
    }
    session.ringTimeoutForIncoming();
    live.send({
      'type': 'call',
      'conv': convId,
      'data': {'action': 'ringing', 'call_id': callId},
    });
    HapticFeedback.heavyImpact();
  }

  /// Answer or Decline on the phone's own call screen.
  void _onRingAction(RingAction action) {
    final current = state;
    final ringing =
        current != null &&
        current.callId == action.ring.callId &&
        current.phase == CallPhase.incoming;
    switch (action.choice) {
      case RingChoice.answer:
        if (ringing) {
          unawaited(current.accept());
        } else {
          _answerLater(action.ring);
        }
      case RingChoice.decline:
        // A closed app's decline goes to the server from the background.
        if (ringing) current.decline();
    }
  }

  /// Connects a call answered while the app was closed: asks the caller to
  /// send it again, now that this phone is listening.
  void _answerLater(Ring ring) {
    if (_answering?.callId == ring.callId || state?.callId == ring.callId) {
      return;
    }
    _answering = ring;
    _answerTimeout?.cancel();
    _answerTimeout = Timer(const Duration(seconds: 30), () {
      if (_answering?.callId != ring.callId) return;
      _answering = null;
      _ringer?.end(ring.callId);
      rootNavigatorKey.currentContext?.showMessage(
        tr('The call could not be connected.'),
        tone: Tone.warning,
      );
    });
    final live = ref.read(realtimeProvider);
    void ready() => live.send({
      'type': 'call',
      'conv': ring.convId,
      'data': {'action': 'ready', 'call_id': ring.callId},
    });
    if (live.connected.value) {
      ready();
      return;
    }
    // Right after opening, the live connection is still starting.
    void onConnected() {
      if (!live.connected.value) return;
      live.connected.removeListener(onConnected);
      if (_answering?.callId == ring.callId) ready();
    }

    live.connected.addListener(onConnected);
    ref.onDispose(() => live.connected.removeListener(onConnected));
  }

  /// Starts a call to the other person in a chat.
  Future<CallSession?> call(Conversation c, {bool video = false}) async {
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
      video: video,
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

/// Calls the other person in a chat, if the live connection is up. A video
/// call starts with this phone's camera on.
Future<void> startCall(
  BuildContext context,
  WidgetRef ref,
  Conversation c, {
  bool video = false,
}) async {
  if (!ref.read(realtimeProvider).connected.value) {
    context.showMessage(
      tr('Calls need an internet connection. Try again in a moment.'),
    );
    return;
  }
  final session = await ref
      .read(callManagerProvider.notifier)
      .call(c, video: video);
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
      CallPhase.incoming =>
        s.peerCamera ? tr('Incoming video call') : tr('Incoming call'),
      CallPhase.connecting => tr('Connecting…'),
      CallPhase.active => durationLabel(s.elapsed.inMilliseconds),
      CallPhase.ended => s.endNote ?? tr('Call ended'),
    };
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.session;
    const light = Colors.white;
    final live =
        s.videoReady &&
        (s.phase == CallPhase.connecting || s.phase == CallPhase.active);
    // The other person's picture fills the screen while their camera is on.
    final showPeer = live && s.peerCamera;
    final showSelf = live && s.camera;
    final shadow = [const Shadow(blurRadius: 8, color: Colors.black54)];

    final status = Text(
      _status(),
      style: context.text.titleMedium!.copyWith(
        color: light.withValues(alpha: 0.85),
        shadows: shadow,
      ),
    );

    return PopScope(
      canPop: s.phase == CallPhase.ended,
      child: Scaffold(
        backgroundColor: const Color(0xFF120E1D),
        body: Stack(
          children: [
            Positioned.fill(
              child: showPeer
                  ? RTCVideoView(
                      s.peerVideo,
                      objectFit:
                          RTCVideoViewObjectFit.RTCVideoViewObjectFitCover,
                    )
                  // A plum glow behind the photo, bleeding into indigo, then
                  // into night.
                  : const DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: RadialGradient(
                          center: Alignment(0, -0.35),
                          radius: 1.1,
                          colors: [
                            Color(0xFF7C285B),
                            Color(0xFF3A326A),
                            Color(0xFF0D0B12),
                          ],
                          stops: [0, 0.45, 1],
                        ),
                      ),
                    ),
            ),
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(AppTheme.gapXl),
                child: Column(
                  children: [
                    if (showPeer) ...[
                      // Name and time stay small at the top, out of the way.
                      Align(
                        alignment: Alignment.topLeft,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              s.peerName,
                              style: context.text.titleLarge!.copyWith(
                                color: light,
                                shadows: shadow,
                              ),
                            ),
                            status,
                          ],
                        ),
                      ),
                      const Spacer(),
                    ] else ...[
                      const Spacer(),
                      _Avatar(session: s),
                      const SizedBox(height: AppTheme.gapLg),
                      Text(
                        s.peerName,
                        style: context.text.headlineSmall!.copyWith(
                          color: light,
                        ),
                      ),
                      const SizedBox(height: AppTheme.gapSm),
                      status,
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
                      const Spacer(),
                    ],
                    if (s.cameraNote != null) ...[
                      Text(
                        s.cameraNote!,
                        textAlign: TextAlign.center,
                        style: context.text.bodyMedium!.copyWith(
                          color: light,
                          shadows: shadow,
                        ),
                      ),
                      const SizedBox(height: AppTheme.gapMd),
                    ],
                    // Plays the other person's voice in browsers.
                    if (kIsWeb && s.videoReady)
                      SizedBox(
                        width: 1,
                        height: 1,
                        child: RTCVideoView(s.renderer),
                      ),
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
                            label: s.peerCamera ? tr('Voice') : tr('Answer'),
                            color: const Color(0xFF1E8E3E),
                            onPressed: s.accept,
                          ),
                          // Answering a video call by voice keeps this
                          // camera off; the other person still shows theirs.
                          if (s.peerCamera)
                            _RoundButton(
                              icon: Icons.videocam_rounded,
                              label: tr('Video'),
                              color: const Color(0xFF1E8E3E),
                              onPressed: () => s.accept(withVideo: true),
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
                          if (s.canVideo)
                            _RoundButton(
                              icon: s.camera
                                  ? Icons.videocam_rounded
                                  : Icons.videocam_off_rounded,
                              label: tr('Camera'),
                              color: s.camera ? Colors.white54 : Colors.white24,
                              onPressed: s.toggleCamera,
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
                              color: s.speaker
                                  ? Colors.white54
                                  : Colors.white24,
                              onPressed: s.toggleSpeaker,
                            ),
                        ],
                      ),
                    const SizedBox(height: AppTheme.gapXl),
                  ],
                ),
              ),
            ),
            if (showSelf)
              Positioned(
                top: MediaQuery.paddingOf(context).top + AppTheme.gapLg,
                right: AppTheme.gapLg,
                child: _SelfView(session: s),
              ),
          ],
        ),
      ),
    );
  }
}

/// The other person's initials, with rings spreading while the call is
/// reaching someone.
class _Avatar extends StatelessWidget {
  const _Avatar({required this.session});

  final CallSession session;

  @override
  Widget build(BuildContext context) {
    final avatar = CircleAvatar(
      radius: 48,
      backgroundColor: context.colors.primary,
      foregroundColor: context.colors.onPrimary,
      child: Text(
        initials(session.peerName),
        style: context.text.headlineMedium!.copyWith(color: Colors.white),
      ),
    );
    final reaching = switch (session.phase) {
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
                color: const Color(0xFFC2B7F5),
                size: 96,
                rings: 3,
                child: avatar,
              )
            : avatar,
      ),
    );
  }
}

/// This phone's own picture in a corner, with a button to switch to the
/// back camera and show the problem.
class _SelfView extends StatelessWidget {
  const _SelfView({required this.session});

  final CallSession session;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppTheme.radiusMd),
      child: SizedBox(
        width: 108,
        height: 152,
        child: Stack(
          children: [
            Positioned.fill(
              child: ColoredBox(
                color: Colors.black,
                child: RTCVideoView(
                  session.selfVideo,
                  mirror: session.frontCamera,
                  objectFit: RTCVideoViewObjectFit.RTCVideoViewObjectFitCover,
                ),
              ),
            ),
            if (!kIsWeb)
              Positioned(
                right: 4,
                bottom: 4,
                child: IconButton(
                  tooltip: tr('Switch camera'),
                  onPressed: session.switchCamera,
                  style: IconButton.styleFrom(
                    backgroundColor: Colors.black45,
                    foregroundColor: Colors.white,
                    fixedSize: const Size(36, 36),
                    minimumSize: const Size(36, 36),
                    padding: EdgeInsets.zero,
                  ),
                  icon: const Icon(Icons.cameraswitch_rounded, size: 20),
                ),
              ),
          ],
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
