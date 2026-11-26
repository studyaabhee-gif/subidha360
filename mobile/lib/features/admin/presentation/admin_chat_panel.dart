import 'dart:typed_data';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/extensions/context_extensions.dart';
import '../../../core/theme/app_theme.dart';
import '../data/admin_api.dart';
import '../domain/admin_models.dart';
import 'admin_widgets.dart';

/// Every chat on a job, for deciding a dispute. Shows what the two people
/// no longer see: hidden numbers, earlier edits and deleted messages.
class AdminChatsPanel extends StatelessWidget {
  const AdminChatsPanel({required this.detail, required this.who, super.key});

  final JobDetail detail;
  final String Function(String userId) who;

  @override
  Widget build(BuildContext context) {
    final d = detail;
    final muted = context.text.bodySmall!.copyWith(
      color: context.palette.muted,
    );
    final byChat = <String, List<MessageRow>>{};
    for (final m in d.messages) {
      byChat.putIfAbsent(m.convId, () => []).add(m);
    }
    final chats = [
      ...d.chats.where((c) => byChat.containsKey(c.id)),
      // Messages from before chats were kept per provider.
      if (byChat.containsKey(''))
        const ChatRow(id: '', providerId: '', providerName: ''),
    ];

    return Panel(
      title: 'Chats (${d.messages.length} messages)',
      child: d.messages.isEmpty
          ? Text('No messages.', style: muted)
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Read chats only to decide a dispute or claim. Text in '
                  'brackets was hidden from, edited or deleted for the two people.',
                  style: muted,
                ),
                for (final c in chats) ...[
                  const SizedBox(height: AppTheme.gapMd),
                  if (chats.length > 1 || c.providerId.isNotEmpty)
                    Text(
                      c.providerId.isEmpty
                          ? 'Earlier messages'
                          : 'With ${c.providerName.isEmpty ? who(c.providerId) : c.providerName}',
                      style: context.text.titleSmall,
                    ),
                  for (final m in byChat[c.id] ?? const <MessageRow>[])
                    _MessageLine(
                      jobId: d.summary.id,
                      message: m,
                      who: who,
                      when: dateTime(m.createdAt),
                    ),
                ],
              ],
            ),
    );
  }
}

class _MessageLine extends StatelessWidget {
  const _MessageLine({
    required this.jobId,
    required this.message,
    required this.who,
    required this.when,
  });

  final String jobId;
  final MessageRow message;
  final String Function(String userId) who;
  final String when;

  String _content() {
    final m = message;
    String seconds(int s) =>
        '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';
    return switch (m.kind) {
      'photo' => 'Photo${m.body.isEmpty ? '' : ': ${m.body}'}',
      'voice' => 'Voice message (${seconds(m.durationMs ~/ 1000)})',
      'location' => 'Shared a location',
      'call' =>
        m.callOutcome == 'answered'
            ? 'Call, ${seconds(m.callSeconds)}'
            : 'Call, ${m.callOutcome}',
      _ => m.body,
    };
  }

  @override
  Widget build(BuildContext context) {
    final m = message;
    final muted = context.text.bodySmall!.copyWith(
      color: context.palette.muted,
    );
    final flagged = context.text.bodySmall!.copyWith(
      color: context.colors.error,
      fontStyle: FontStyle.italic,
    );
    final deletedRevision = m.deleted && m.history.isNotEmpty
        ? m.history.last
        : null;
    final earlier = m.history.where((h) => h.action == 'edited').toList();
    final fileId = m.fileId.isNotEmpty
        ? m.fileId
        : deletedRevision?.fileId ?? '';
    final fileType = m.fileType.isNotEmpty
        ? m.fileType
        : deletedRevision?.fileType ?? '';

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: '${who(m.senderId)}  ',
                  style: context.text.titleSmall,
                ),
                if (m.deleted)
                  TextSpan(
                    text: '[Deleted: ${deletedRevision?.body ?? ''}]',
                    style: flagged,
                  )
                else
                  TextSpan(text: _content()),
                TextSpan(text: '   $when', style: muted),
              ],
            ),
          ),
          if (m.original.isNotEmpty)
            Text('[Before hiding: ${m.original}]', style: flagged),
          for (final e in earlier) Text('[Earlier: ${e.body}]', style: flagged),
          if (m.lat != null && m.lng != null)
            TextButton(
              style: TextButton.styleFrom(padding: EdgeInsets.zero),
              onPressed: () => launchUrl(
                Uri.parse('https://www.google.com/maps?q=${m.lat},${m.lng}'),
                mode: LaunchMode.externalApplication,
              ),
              child: Text(
                'Open map (${m.lat!.toStringAsFixed(5)}, ${m.lng!.toStringAsFixed(5)})',
              ),
            ),
          if (fileId.isNotEmpty)
            _FileButton(jobId: jobId, fileId: fileId, type: fileType),
        ],
      ),
    );
  }
}

class _FileButton extends ConsumerStatefulWidget {
  const _FileButton({
    required this.jobId,
    required this.fileId,
    required this.type,
  });

  final String jobId;
  final String fileId;
  final String type;

  @override
  ConsumerState<_FileButton> createState() => _FileButtonState();
}

class _FileButtonState extends ConsumerState<_FileButton> {
  AudioPlayer? _player;
  var _busy = false;

  @override
  void dispose() {
    _player?.dispose();
    super.dispose();
  }

  Future<void> _open() async {
    setState(() => _busy = true);
    try {
      final Uint8List bytes = await ref
          .read(adminApiProvider)
          .chatFile(widget.jobId, widget.fileId);
      if (!mounted) return;
      if (widget.type.startsWith('image/')) {
        await showDialog<void>(
          context: context,
          builder: (_) =>
              Dialog(child: InteractiveViewer(child: Image.memory(bytes))),
        );
      } else {
        final player = _player ??= AudioPlayer();
        await player.play(BytesSource(bytes, mimeType: widget.type));
      }
    } catch (error) {
      if (mounted) context.showError(error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final photo = widget.type.startsWith('image/');
    return TextButton.icon(
      style: TextButton.styleFrom(padding: EdgeInsets.zero),
      onPressed: _busy ? null : _open,
      icon: Icon(
        photo ? Icons.photo_outlined : Icons.play_arrow_rounded,
        size: 18,
      ),
      label: Text(photo ? 'View photo' : 'Play voice message'),
    );
  }
}
