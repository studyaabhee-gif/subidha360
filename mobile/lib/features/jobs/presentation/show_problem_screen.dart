import 'dart:async';
import 'dart:typed_data';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/extensions/context_extensions.dart';
import '../../../core/l10n/tr.dart';
import '../../../core/theme/app_theme.dart';
import '../domain/categories.dart';
import 'create_job_screen.dart';
import 'problem_photos.dart';
import 'problem_videos.dart';

const _maxPhotoBytes = 5 * 1024 * 1024;

/// Show the problem: choose what kind of work it is, then take photos and
/// short videos for providers to see. Continues to the job form.
class ShowProblemScreen extends StatefulWidget {
  const ShowProblemScreen({super.key});

  @override
  State<ShowProblemScreen> createState() => _ShowProblemScreenState();
}

class _ShowProblemScreenState extends State<ShowProblemScreen> {
  ServiceCategory? _category;

  @override
  Widget build(BuildContext context) {
    final category = _category;
    if (category != null) {
      return _CaptureStep(
        category: category,
        onBack: () => setState(() => _category = null),
      );
    }
    return Scaffold(
      appBar: AppBar(title: Text(tr('Show the problem'))),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: ListView(
            padding: const EdgeInsets.all(AppTheme.gapLg),
            children: [
              Text(tr('What needs fixing?'), style: context.text.titleLarge),
              const SizedBox(height: AppTheme.gapXs),
              Text(
                tr(
                  'Choose the kind of work, then take photos or a short video. '
                  'Providers see them before they bid.',
                ),
                style: context.text.bodyMedium!.copyWith(
                  color: context.palette.muted,
                ),
              ),
              const SizedBox(height: AppTheme.gapLg),
              LayoutBuilder(
                builder: (context, constraints) => GridView.count(
                  crossAxisCount: constraints.maxWidth > 560 ? 4 : 2,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: AppTheme.gapSm,
                  crossAxisSpacing: AppTheme.gapSm,
                  childAspectRatio: 1.15,
                  children: [
                    for (final category in serviceCategories)
                      CategoryOption(
                        category: category,
                        selected: false,
                        onTap: () => setState(() => _category = category),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

enum _Mode { photo, video }

class _CaptureStep extends StatefulWidget {
  const _CaptureStep({required this.category, required this.onBack});

  final ServiceCategory category;
  final VoidCallback onBack;

  @override
  State<_CaptureStep> createState() => _CaptureStepState();
}

class _CaptureStepState extends State<_CaptureStep>
    with WidgetsBindingObserver {
  List<CameraDescription> _cameras = const [];
  CameraDescription? _lens;
  CameraController? _camera;

  /// Why the camera can't be used, shown instead of the viewfinder.
  String? _problem;
  var _mode = _Mode.photo;
  var _torch = false;
  var _busy = false;
  final _photos = <Uint8List>[];
  final _videos = <XFile>[];

  /// Counts up while recording, which stops itself at [maxVideoLength].
  Timer? _ticker;
  var _recorded = Duration.zero;

  bool get _recording => _camera?.value.isRecordingVideo ?? false;
  bool get _photosFull => _photos.length >= maxJobPhotos;
  bool get _videosFull => _videos.length >= maxJobVideos;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _start();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _ticker?.cancel();
    _camera?.dispose();
    super.dispose();
  }

  // The camera must be released while the app is in the background, and
  // opened again when it returns.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final camera = _camera;
    if (camera == null || !camera.value.isInitialized) return;
    if (state == AppLifecycleState.inactive) {
      _ticker?.cancel();
      _camera = null;
      camera.dispose();
      if (mounted) setState(() {});
    } else if (state == AppLifecycleState.resumed && _lens != null) {
      _open(_lens!);
    }
  }

  Future<void> _start() async {
    try {
      _cameras = await availableCameras();
    } on CameraException {
      _cameras = const [];
    }
    if (!mounted) return;
    if (_cameras.isEmpty) {
      setState(
        () =>
            _problem = tr('No camera found. Choose from your gallery instead.'),
      );
      return;
    }
    await _open(
      _cameras.firstWhere(
        (c) => c.lensDirection == CameraLensDirection.back,
        orElse: () => _cameras.first,
      ),
    );
  }

  Future<void> _open(CameraDescription lens) async {
    final old = _camera;
    _camera = null;
    await old?.dispose();
    final camera = CameraController(
      lens,
      // About 720p, with the bitrate capped so a 30 second clip stays well
      // under the upload limit on mobile data.
      ResolutionPreset.high,
      videoBitrate: 2000000,
      imageFormatGroup: ImageFormatGroup.jpeg,
    );
    try {
      await camera.initialize();
    } on CameraException catch (e) {
      await camera.dispose();
      if (!mounted) return;
      setState(() {
        _problem = switch (e.code) {
          'CameraAccessDenied' ||
          'CameraAccessDeniedWithoutPrompt' ||
          'CameraAccessRestricted' => tr(
            'Camera access is off. Allow it in your phone settings, or choose from your gallery.',
          ),
          'AudioAccessDenied' ||
          'AudioAccessDeniedWithoutPrompt' ||
          'AudioAccessRestricted' => tr(
            'Microphone access is off, so videos cannot be recorded. Allow it in your phone settings.',
          ),
          _ => tr(
            "The camera couldn't start. Choose from your gallery instead.",
          ),
        };
      });
      return;
    }
    if (!mounted) {
      await camera.dispose();
      return;
    }
    setState(() {
      _lens = lens;
      _camera = camera;
      _problem = null;
      _torch = false;
    });
  }

  Future<void> _flip() async {
    if (_cameras.length < 2 || _recording) return;
    final next = _cameras.firstWhere(
      (c) => c.lensDirection != _lens?.lensDirection,
      orElse: () => _cameras.first,
    );
    await _open(next);
  }

  Future<void> _toggleTorch() async {
    final camera = _camera;
    if (camera == null) return;
    try {
      await camera.setFlashMode(_torch ? FlashMode.off : FlashMode.torch);
      setState(() => _torch = !_torch);
    } on CameraException {
      if (mounted) context.showMessage(tr('This camera has no light.'));
    }
  }

  Future<void> _shutter() async {
    final camera = _camera;
    if (camera == null || _busy) return;
    if (_mode == _Mode.photo) {
      await _takePhoto(camera);
    } else if (_recording) {
      await _stopRecording();
    } else {
      await _startRecording(camera);
    }
  }

  Future<void> _takePhoto(CameraController camera) async {
    if (_photosFull) {
      context.showMessage(
        tr('You can add up to {0} photos.', ['$maxJobPhotos']),
      );
      return;
    }
    setState(() => _busy = true);
    try {
      final bytes = await (await camera.takePicture()).readAsBytes();
      if (!mounted) return;
      if (bytes.length > _maxPhotoBytes) {
        context.showMessage(tr('Photos can be up to 5 MB. Try a smaller one.'));
      } else {
        setState(() => _photos.add(bytes));
      }
    } on CameraException {
      if (mounted) {
        context.showMessage(tr("The photo wasn't taken. Try again."));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _startRecording(CameraController camera) async {
    if (_videosFull) {
      context.showMessage(
        tr('You can add up to {0} videos.', ['$maxJobVideos']),
      );
      return;
    }
    try {
      await camera.startVideoRecording();
    } on CameraException {
      if (mounted) {
        context.showMessage(tr("Recording didn't start. Try again."));
      }
      return;
    }
    _recorded = Duration.zero;
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      setState(() => _recorded += const Duration(seconds: 1));
      if (_recorded >= maxVideoLength) _stopRecording();
    });
    setState(() {});
  }

  Future<void> _stopRecording() async {
    final camera = _camera;
    _ticker?.cancel();
    _ticker = null;
    if (camera == null || !camera.value.isRecordingVideo) return;
    setState(() => _busy = true);
    try {
      final video = await camera.stopVideoRecording();
      if (!mounted) return;
      if (await videoFits(context, video)) setState(() => _videos.add(video));
    } on CameraException {
      if (mounted) {
        context.showMessage(tr("The video wasn't saved. Try again."));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _fromGallery() async {
    if (_recording) return;
    if (_mode == _Mode.photo) {
      final room = maxJobPhotos - _photos.length;
      if (room <= 0) {
        context.showMessage(
          tr('You can add up to {0} photos.', ['$maxJobPhotos']),
        );
        return;
      }
      final added = await pickProblemPhotos(context, room: room);
      if (mounted && added.isNotEmpty) setState(() => _photos.addAll(added));
    } else {
      if (_videosFull) {
        context.showMessage(
          tr('You can add up to {0} videos.', ['$maxJobVideos']),
        );
        return;
      }
      final video = await pickProblemVideo(context);
      if (mounted && video != null) setState(() => _videos.add(video));
    }
  }

  void _next() {
    if (_recording) return;
    context.pushReplacement(
      '/jobs/new?category=${widget.category.id}',
      extra: ProblemMedia(photos: [..._photos], videos: [..._videos]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final camera = _camera;
    final ready = camera != null && camera.value.isInitialized;
    final count = _photos.length + _videos.length;
    return PopScope(
      // Back from the camera returns to the categories first.
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !_recording) widget.onBack();
      },
      child: Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(
          backgroundColor: Colors.black,
          foregroundColor: Colors.white,
          leading: BackButton(onPressed: _recording ? null : widget.onBack),
          title: Text(widget.category.name),
          actions: [
            if (ready &&
                camera.description.lensDirection == CameraLensDirection.back)
              IconButton(
                tooltip: _torch ? tr('Light off') : tr('Light on'),
                onPressed: _toggleTorch,
                icon: Icon(
                  _torch
                      ? Icons.flashlight_off_rounded
                      : Icons.flashlight_on_rounded,
                ),
              ),
            if (_cameras.length > 1)
              IconButton(
                tooltip: tr('Switch camera'),
                onPressed: _recording ? null : _flip,
                icon: const Icon(Icons.cameraswitch_rounded),
              ),
          ],
        ),
        body: SafeArea(
          top: false,
          child: Column(
            children: [
              Expanded(
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    if (ready)
                      Center(child: CameraPreview(camera))
                    else if (_problem != null)
                      Center(
                        child: Padding(
                          padding: const EdgeInsets.all(AppTheme.gapXl),
                          child: Text(
                            _problem!,
                            textAlign: TextAlign.center,
                            style: context.text.bodyLarge!.copyWith(
                              color: Colors.white,
                            ),
                          ),
                        ),
                      )
                    else
                      const Center(child: CircularProgressIndicator()),
                    if (_recording)
                      Positioned(
                        top: AppTheme.gapMd,
                        left: 0,
                        right: 0,
                        child: Center(child: _RecordingBadge(_recorded)),
                      ),
                    if (ready && !_recording && count == 0)
                      Positioned(
                        bottom: AppTheme.gapMd,
                        left: AppTheme.gapLg,
                        right: AppTheme.gapLg,
                        child: Text(
                          _mode == _Mode.photo
                              ? tr('Get close to the problem, in good light.')
                              : tr(
                                  'Show the problem and say what happens. Up to 30 seconds.',
                                ),
                          textAlign: TextAlign.center,
                          style: context.text.bodyMedium!.copyWith(
                            color: Colors.white,
                            shadows: const [Shadow(blurRadius: 6)],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              _Tray(
                photos: _photos,
                videos: _videos,
                onRemovePhoto: (i) => setState(() => _photos.removeAt(i)),
                onRemoveVideo: (i) => setState(() => _videos.removeAt(i)),
              ),
              _Controls(
                mode: _mode,
                recording: _recording,
                canShoot: ready && !_busy,
                count: count,
                onMode: (mode) => setState(() => _mode = mode),
                onShutter: _shutter,
                onGallery: _fromGallery,
                onNext: count == 0 || _recording ? null : _next,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RecordingBadge extends StatelessWidget {
  const _RecordingBadge(this.recorded);

  final Duration recorded;

  @override
  Widget build(BuildContext context) {
    final left = maxVideoLength - recorded;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.red.shade700,
        borderRadius: BorderRadius.circular(99),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.fiber_manual_record,
              color: Colors.white,
              size: 14,
            ),
            const SizedBox(width: 6),
            Text(
              tr('Recording · {0}s left', ['${left.inSeconds}']),
              style: context.text.labelLarge!.copyWith(color: Colors.white),
            ),
          ],
        ),
      ),
    );
  }
}

/// What has been captured so far, with a way to remove each.
class _Tray extends StatelessWidget {
  const _Tray({
    required this.photos,
    required this.videos,
    required this.onRemovePhoto,
    required this.onRemoveVideo,
  });

  final List<Uint8List> photos;
  final List<XFile> videos;
  final ValueChanged<int> onRemovePhoto;
  final ValueChanged<int> onRemoveVideo;

  @override
  Widget build(BuildContext context) {
    if (photos.isEmpty && videos.isEmpty) return const SizedBox.shrink();
    Widget remove(VoidCallback onPressed, String label) => Positioned(
      top: 0,
      right: 0,
      child: IconButton.filledTonal(
        tooltip: label,
        visualDensity: VisualDensity.compact,
        iconSize: 14,
        onPressed: onPressed,
        icon: const Icon(Icons.close_rounded),
      ),
    );
    return SizedBox(
      height: 84,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(
          horizontal: AppTheme.gapMd,
          vertical: AppTheme.gapSm,
        ),
        children: [
          for (var i = 0; i < photos.length; i++)
            Padding(
              padding: const EdgeInsets.only(right: AppTheme.gapSm),
              child: Stack(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(AppTheme.radiusSm),
                    child: Image.memory(
                      photos[i],
                      width: 68,
                      height: 68,
                      fit: BoxFit.cover,
                    ),
                  ),
                  remove(() => onRemovePhoto(i), tr('Remove photo')),
                ],
              ),
            ),
          for (var i = 0; i < videos.length; i++)
            Padding(
              padding: const EdgeInsets.only(right: AppTheme.gapSm),
              child: Stack(
                children: [
                  VideoTile(
                    size: 68,
                    onTap: () => showVideo(
                      context,
                      controller: () async => localVideoController(videos[i]),
                    ),
                  ),
                  remove(() => onRemoveVideo(i), tr('Remove video')),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _Controls extends StatelessWidget {
  const _Controls({
    required this.mode,
    required this.recording,
    required this.canShoot,
    required this.count,
    required this.onMode,
    required this.onShutter,
    required this.onGallery,
    required this.onNext,
  });

  final _Mode mode;
  final bool recording;
  final bool canShoot;
  final int count;
  final ValueChanged<_Mode> onMode;
  final VoidCallback onShutter;
  final VoidCallback onGallery;
  final VoidCallback? onNext;

  @override
  Widget build(BuildContext context) {
    final video = mode == _Mode.video;
    final String shutterLabel;
    if (!video) {
      shutterLabel = tr('Take photo');
    } else {
      shutterLabel = recording ? tr('Stop recording') : tr('Start recording');
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppTheme.gapLg,
        AppTheme.gapSm,
        AppTheme.gapLg,
        AppTheme.gapLg,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (!recording)
            SegmentedButton<_Mode>(
              style: SegmentedButton.styleFrom(
                foregroundColor: Colors.white,
                selectedForegroundColor: Colors.black,
                selectedBackgroundColor: Colors.white,
                side: const BorderSide(color: Colors.white54),
              ),
              segments: [
                ButtonSegment(
                  value: _Mode.photo,
                  icon: const Icon(Icons.photo_camera_outlined),
                  label: Text(tr('Photo')),
                ),
                ButtonSegment(
                  value: _Mode.video,
                  icon: const Icon(Icons.videocam_outlined),
                  label: Text(tr('Video')),
                ),
              ],
              selected: {mode},
              showSelectedIcon: false,
              onSelectionChanged: (s) => onMode(s.first),
            ),
          const SizedBox(height: AppTheme.gapMd),
          Row(
            children: [
              Expanded(
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: IconButton(
                    tooltip: tr('Choose from gallery'),
                    color: Colors.white,
                    iconSize: 30,
                    onPressed: recording ? null : onGallery,
                    icon: const Icon(Icons.photo_library_outlined),
                  ),
                ),
              ),
              Semantics(
                button: true,
                label: shutterLabel,
                excludeSemantics: true,
                child: GestureDetector(
                  onTap: canShoot ? onShutter : null,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 150),
                    width: 76,
                    height: 76,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 4),
                    ),
                    padding: EdgeInsets.all(recording ? 20 : 4),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: video ? Colors.red.shade600 : Colors.white,
                        shape: recording ? BoxShape.rectangle : BoxShape.circle,
                        borderRadius: recording
                            ? BorderRadius.circular(6)
                            : null,
                      ),
                    ),
                  ),
                ),
              ),
              Expanded(
                child: Align(
                  alignment: Alignment.centerRight,
                  child: FilledButton(
                    onPressed: onNext,
                    child: Text(
                      count == 0 ? tr('Next') : tr('Next ({0})', ['$count']),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
