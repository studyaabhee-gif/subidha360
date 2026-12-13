import 'dart:io' show File;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:video_player/video_player.dart';

import '../../../core/l10n/tr.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/ui.dart';
import '../data/job_repository.dart';
import '../domain/job.dart';
import '../providers/job_providers.dart';

/// The API's limits: clips per job, and bytes per clip.
const maxJobVideos = 2;
const maxVideoBytes = 30 * 1024 * 1024;

/// The longest clip the camera records. Long enough to show a leak or a
/// noise, short enough to upload on mobile data.
const maxVideoLength = Duration(seconds: 30);

const _tile = 92.0;

/// Photos and clips taken before a job exists. They upload once it's posted.
class ProblemMedia {
  const ProblemMedia({this.photos = const [], this.videos = const []});

  final List<Uint8List> photos;
  final List<XFile> videos;

  bool get isEmpty => photos.isEmpty && videos.isEmpty;
}

/// Checks a recorded or chosen clip, telling the person if it's too large.
Future<bool> videoFits(BuildContext context, XFile video) async {
  if (await video.length() <= maxVideoBytes) return true;
  if (context.mounted) {
    context.showMessage(tr('Videos can be up to 30 MB. Record a shorter one.'));
  }
  return false;
}

/// Opens the gallery for one clip of the problem.
Future<XFile?> pickProblemVideo(BuildContext context) async {
  final video = await ImagePicker().pickVideo(
    source: ImageSource.gallery,
    maxDuration: maxVideoLength,
  );
  if (video == null || !context.mounted) return null;
  return await videoFits(context, video) ? video : null;
}

/// A player for a clip on this device, before it's posted.
VideoPlayerController localVideoController(XFile video) => kIsWeb
    // On the web a picked file's path is a blob address.
    ? VideoPlayerController.networkUrl(Uri.parse(video.path))
    : VideoPlayerController.file(File(video.path));

/// A square tile standing for one clip, with a play mark.
class VideoTile extends StatelessWidget {
  const VideoTile({required this.onTap, this.size = _tile, super.key});

  final VoidCallback? onTap;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: tr('Play video'),
      excludeSemantics: true,
      child: Material(
        color: const Color(0xFF1B2430),
        borderRadius: BorderRadius.circular(AppTheme.radiusMd),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox.square(
            dimension: size,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(
                  Icons.play_circle_fill_rounded,
                  color: Colors.white,
                  size: 32,
                ),
                const SizedBox(height: 2),
                Text(
                  tr('Video'),
                  style: context.text.labelSmall!.copyWith(
                    color: Colors.white70,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _AddVideoTile extends StatelessWidget {
  const _AddVideoTile({required this.onTap});

  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: tr('Add a video'),
      excludeSemantics: true,
      child: Material(
        color: context.colors.primaryContainer,
        borderRadius: BorderRadius.circular(AppTheme.radiusMd),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox.square(
            dimension: _tile,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.video_call_outlined,
                  color: context.colors.onPrimaryContainer,
                ),
                const SizedBox(height: AppTheme.gapXs),
                Text(
                  tr('Add video'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.text.labelSmall!.copyWith(
                    color: context.colors.onPrimaryContainer,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _RemoveButton extends StatelessWidget {
  const _RemoveButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Positioned(
      top: 2,
      right: 2,
      child: IconButton.filledTonal(
        tooltip: tr('Remove video'),
        visualDensity: VisualDensity.compact,
        iconSize: 16,
        onPressed: onPressed,
        icon: const Icon(Icons.close_rounded),
      ),
    );
  }
}

/// Collects clips while a job is being written.
class ProblemVideoPicker extends StatelessWidget {
  const ProblemVideoPicker({
    required this.videos,
    required this.onChanged,
    super.key,
  });

  final List<XFile> videos;
  final ValueChanged<List<XFile>> onChanged;

  Future<void> _add(BuildContext context) async {
    final video = await pickProblemVideo(context);
    if (video != null) onChanged([...videos, video]);
  }

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: AppTheme.gapSm,
      runSpacing: AppTheme.gapSm,
      children: [
        for (var i = 0; i < videos.length; i++)
          Stack(
            children: [
              VideoTile(
                onTap: () => showVideo(
                  context,
                  controller: () async => localVideoController(videos[i]),
                ),
              ),
              _RemoveButton(
                onPressed: () => onChanged([...videos]..removeAt(i)),
              ),
            ],
          ),
        if (videos.length < maxJobVideos)
          _AddVideoTile(onTap: () => _add(context)),
      ],
    );
  }
}

/// A job's clips. Providers watch them to understand and price the work.
class JobVideos extends ConsumerStatefulWidget {
  const JobVideos({required this.job, required this.seeker, super.key});

  final Job job;
  final bool seeker;

  @override
  ConsumerState<JobVideos> createState() => _JobVideosState();
}

class _JobVideosState extends ConsumerState<JobVideos> {
  /// The share of a clip sent so far, while one is uploading.
  double? _sent;

  Job get _job => widget.job;
  bool get _canEdit => widget.seeker && _job.canChange;

  Future<void> _add() async {
    final video = await pickProblemVideo(context);
    if (video == null) return;
    setState(() => _sent = 0);
    try {
      await ref
          .read(jobRepositoryProvider)
          .uploadVideo(
            _job.id,
            await video.readAsBytes(),
            onProgress: (sent) {
              if (mounted) setState(() => _sent = sent);
            },
          );
    } catch (error) {
      if (mounted) context.showError(error);
    } finally {
      ref.invalidate(jobDetailProvider(_job.id));
      if (mounted) setState(() => _sent = null);
    }
  }

  Future<void> _delete(String videoId) async {
    try {
      await ref.read(jobRepositoryProvider).deleteVideo(_job.id, videoId);
    } catch (error) {
      if (mounted) context.showError(error);
    } finally {
      ref.invalidate(jobDetailProvider(_job.id));
    }
  }

  void _play(String videoId) {
    final jobs = ref.read(jobRepositoryProvider);
    showVideo(
      context,
      controller: () async => VideoPlayerController.networkUrl(
        await jobs.videoLink(_job.id, videoId),
      ),
      onDelete: _canEdit ? () => _delete(videoId) : null,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_job.videoIds.isEmpty && !_canEdit) return const SizedBox.shrink();
    final sent = _sent;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionTitle(tr('Videos of the problem')),
        Wrap(
          spacing: AppTheme.gapSm,
          runSpacing: AppTheme.gapSm,
          children: [
            for (final id in _job.videoIds) VideoTile(onTap: () => _play(id)),
            if (_canEdit && _job.videoIds.length < maxJobVideos)
              _AddVideoTile(onTap: sent != null ? null : _add),
          ],
        ),
        if (sent != null) ...[
          const SizedBox(height: AppTheme.gapSm),
          LinearProgressIndicator(value: sent),
          const SizedBox(height: AppTheme.gapXs),
          Text(
            tr('Uploading video... {0}%', ['${(sent * 100).round()}']),
            style: context.text.bodySmall!.copyWith(
              color: context.palette.muted,
            ),
          ),
        ],
      ],
    );
  }
}

/// Plays one clip in a dialog. [controller] is made when the dialog opens,
/// because a playback link only lasts a few minutes.
Future<void> showVideo(
  BuildContext context, {
  required Future<VideoPlayerController> Function() controller,
  VoidCallback? onDelete,
}) {
  return showDialog<void>(
    context: context,
    builder: (_) => _VideoDialog(controller: controller, onDelete: onDelete),
  );
}

class _VideoDialog extends StatefulWidget {
  const _VideoDialog({required this.controller, this.onDelete});

  final Future<VideoPlayerController> Function() controller;
  final VoidCallback? onDelete;

  @override
  State<_VideoDialog> createState() => _VideoDialogState();
}

class _VideoDialogState extends State<_VideoDialog> {
  VideoPlayerController? _video;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _open();
  }

  Future<void> _open() async {
    try {
      final video = await widget.controller();
      if (!mounted) {
        await video.dispose();
        return;
      }
      _video = video;
      video.addListener(_changed);
      await video.initialize();
      await video.play();
    } catch (error) {
      if (mounted) setState(() => _error = error);
    }
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _video
      ?..removeListener(_changed)
      ..dispose();
    super.dispose();
  }

  void _toggle() {
    final video = _video;
    if (video == null) return;
    if (video.value.isPlaying) {
      video.pause();
    } else {
      // Starting again from the end replays the clip.
      if (video.value.position >= video.value.duration) {
        video.seekTo(Duration.zero);
      }
      video.play();
    }
  }

  @override
  Widget build(BuildContext context) {
    final video = _video;
    final ready = video != null && video.value.isInitialized;
    final Widget body;
    if (_error != null || (video?.value.hasError ?? false)) {
      body = Padding(
        padding: const EdgeInsets.all(AppTheme.gapXl),
        child: Text(
          tr("This video couldn't be played. Check your connection."),
          textAlign: TextAlign.center,
          style: const TextStyle(color: Colors.white),
        ),
      );
    } else if (!ready) {
      body = const SizedBox(
        height: 220,
        child: Center(child: CircularProgressIndicator()),
      );
    } else {
      body = GestureDetector(
        onTap: _toggle,
        child: Stack(
          alignment: Alignment.center,
          children: [
            AspectRatio(
              aspectRatio: video.value.aspectRatio,
              child: VideoPlayer(video),
            ),
            if (!video.value.isPlaying)
              const Icon(
                Icons.play_circle_fill_rounded,
                color: Colors.white,
                size: 64,
              ),
          ],
        ),
      );
    }
    return Dialog(
      backgroundColor: Colors.black,
      clipBehavior: Clip.antiAlias,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Flexible(child: Center(child: body)),
          if (ready)
            VideoProgressIndicator(
              video,
              allowScrubbing: true,
              padding: const EdgeInsets.symmetric(vertical: AppTheme.gapSm),
            ),
          ColoredBox(
            color: context.colors.surface,
            child: OverflowBar(
              alignment: MainAxisAlignment.end,
              children: [
                if (widget.onDelete != null)
                  TextButton(
                    style: TextButton.styleFrom(
                      foregroundColor: context.colors.error,
                    ),
                    onPressed: () {
                      Navigator.of(context).pop();
                      widget.onDelete!();
                    },
                    child: Text(tr('Delete video')),
                  ),
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: Text(tr('Close')),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
