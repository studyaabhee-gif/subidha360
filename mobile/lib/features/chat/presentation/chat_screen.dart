import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../core/widgets/glass_sheet.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../core/extensions/date_extensions.dart';
import '../../../core/l10n/tr.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/motion/motion.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/service_icons.dart';
import '../../../core/widgets/ui.dart';
import '../../auth/providers/auth_controller.dart';
import '../../catalog/data/catalog_repository.dart';
import '../../jobs/data/job_repository.dart';
import '../../jobs/domain/job.dart';
import '../../jobs/providers/job_providers.dart';
import '../../support/presentation/support_screens.dart';
import '../data/chat_repository.dart';
import '../domain/chat_models.dart';
import '../providers/chat_providers.dart';
import 'call.dart';
import 'chat_media.dart';
import 'chat_text.dart';
import 'chat_widgets.dart';

part 'chat_screen.g.dart';

/// The chat about a job: with the hired provider, or, before anyone is
/// hired, between the customer and [providerId].
@riverpod
Future<Conversation> jobChat(Ref ref, String jobId, String providerId) => ref
    .watch(chatRepositoryProvider)
    .start(jobId, providerId: providerId.isEmpty ? null : providerId);

/// Opens the chat about a job, starting it if needed.
class JobChatScreen extends ConsumerWidget {
  const JobChatScreen({required this.jobId, this.providerId = '', super.key});

  final String jobId;
  final String providerId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return switch (ref.watch(jobChatProvider(jobId, providerId))) {
      AsyncData(:final value) => ChatScreen(conversationId: value.id),
      AsyncError(:final error) => Scaffold(
        appBar: AppBar(title: Text(tr('Messages'))),
        body: EmptyState(
          icon: Icons.chat_bubble_outline_rounded,
          title: tr("This chat isn't open"),
          message: ApiException.from(error).message,
        ),
      ),
      _ => Scaffold(
        appBar: AppBar(title: Text(tr('Messages'))),
        body: const Center(child: CircularProgressIndicator()),
      ),
    };
  }
}

class ChatScreen extends ConsumerWidget {
  const ChatScreen({required this.conversationId, super.key});

  final String conversationId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final value = ref.watch(chatControllerProvider(conversationId));
    final chat = value.value;
    if (chat == null) {
      return Scaffold(
        appBar: AppBar(title: Text(tr('Messages'))),
        body: value.hasError
            ? EmptyState(
                icon: Icons.chat_bubble_outline_rounded,
                title: tr("This chat couldn't be opened"),
                message: ApiException.from(value.error!).message,
                action: FilledButton(
                  onPressed: () =>
                      ref.invalidate(chatControllerProvider(conversationId)),
                  child: Text(tr('Try again')),
                ),
              )
            : const Center(child: CircularProgressIndicator()),
      );
    }
    final c = chat.conversation;
    final catalog = ref.watch(catalogProvider).value;
    final muted = context.text.bodySmall!.copyWith(
      color: context.palette.muted,
    );

    return Scaffold(
      appBar: AppBar(
        // Sit next to the back arrow, or keep off the edge without one.
        titleSpacing: ModalRoute.of(context)?.impliesAppBarDismissal ?? false
            ? 0
            : AppTheme.gapLg,
        title: Row(
          children: [
            PersonAvatar(name: chatName(c), size: 38, online: c.otherOnline),
            const SizedBox(width: AppTheme.gapMd),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    chatName(c),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.text.titleMedium!.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  // Typing beats online, which beats what the chat is about.
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 180),
                    child: Row(
                      key: ValueKey('${chat.otherTyping}${c.otherOnline}'),
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (chat.otherTyping) ...[
                          TypingDots(color: context.colors.primary, size: 5),
                          const SizedBox(width: 6),
                        ],
                        Flexible(
                          child: Text(
                            chat.otherTyping
                                ? tr('typing…')
                                : c.otherOnline
                                ? tr('Online')
                                : c.iAmProvider
                                ? tr('Customer')
                                : tr('Provider'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: muted.copyWith(
                              color: chat.otherTyping
                                  ? context.colors.primary
                                  : c.otherOnline
                                  ? const Color(0xFF16A34A)
                                  : null,
                              fontWeight: chat.otherTyping || c.otherOnline
                                  ? FontWeight.w600
                                  : null,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(57),
          child: _ContextBar(conversation: c, title: chatTitle(c, catalog)),
        ),
        actions: [
          if (c.canSend) ...[
            IconButton(
              tooltip: tr('Video call in the app'),
              onPressed: () => startCall(context, ref, c, video: true),
              icon: const Icon(Icons.videocam_outlined),
            ),
            IconButton(
              tooltip: tr('Call in the app'),
              onPressed: () => startCall(context, ref, c),
              icon: const Icon(Icons.call_outlined),
            ),
          ],
          _ChatMenu(conversation: c),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: Column(
            children: [
              Expanded(child: _MessageList(chat: chat)),
              if (c.canSend)
                _Composer(conversation: c)
              else
                _ClosedNotice(conversation: c),
            ],
          ),
        ),
      ),
    );
  }
}

/// What the chat is about, pinned under the header: the job and its status,
/// or for a saved provider, a quick way to book them.
class _ContextBar extends StatelessWidget {
  const _ContextBar({required this.conversation, required this.title});

  final Conversation conversation;
  final String title;

  @override
  Widget build(BuildContext context) {
    final c = conversation;
    final status = c.direct || c.jobStatus == JobStatus.unknown
        ? null
        : c.jobStatus.label;
    final VoidCallback? open = c.direct
        ? (c.iAmProvider
              ? null
              : () => context.push('/jobs/new?provider=${c.other.id}'))
        : () => context.push('/jobs/${c.jobId}');
    return Container(
      decoration: BoxDecoration(
        color: context.colors.surface,
        border: Border(
          top: BorderSide(color: context.palette.line),
          bottom: BorderSide(color: context.palette.line),
        ),
      ),
      child: InkWell(
        onTap: c.direct ? null : open,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppTheme.gapLg,
            AppTheme.gapSm,
            AppTheme.gapSm,
            AppTheme.gapSm,
          ),
          child: Row(
            children: [
              if (c.direct)
                const IconTile(icon: Icons.bookmark_rounded, size: 36)
              else
                ServiceGlyph(categoryId: c.categoryId, size: 36),
              const SizedBox(width: AppTheme.gapMd),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.text.titleSmall,
                    ),
                    Text(
                      c.direct
                          ? (c.iAmProvider
                                ? tr('This customer saved you')
                                : tr('Message or book them any time'))
                          : status ?? '',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.text.bodySmall!.copyWith(
                        color: context.palette.muted,
                      ),
                    ),
                  ],
                ),
              ),
              if (c.direct && open != null)
                FilledButton.tonal(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(0, 36),
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    visualDensity: VisualDensity.compact,
                  ),
                  onPressed: open,
                  child: Text(tr('New job')),
                )
              else if (!c.direct)
                Padding(
                  padding: const EdgeInsets.only(right: AppTheme.gapSm),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        tr('View job'),
                        style: context.text.labelMedium!.copyWith(
                          color: context.colors.primary,
                        ),
                      ),
                      Icon(
                        Icons.chevron_right_rounded,
                        size: 18,
                        color: context.colors.primary,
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

class _ClosedNotice extends ConsumerWidget {
  const _ClosedNotice({required this.conversation});

  final Conversation conversation;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = conversation;
    return SafeArea(
      top: false,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(AppTheme.gapLg),
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: context.palette.line)),
        ),
        child: Column(
          children: [
            Text(
              closedText(c.closedReason),
              textAlign: TextAlign.center,
              style: context.text.bodySmall!.copyWith(
                color: context.palette.muted,
              ),
            ),
            if (c.closedReason == ClosedReason.blockedByYou)
              TextButton(
                onPressed: () => ref
                    .read(chatControllerProvider(c.id).notifier)
                    .setBlocked(false)
                    .catchError((Object e) {
                      if (context.mounted) context.showError(e);
                    }),
                child: Text(tr('Unblock')),
              ),
            if (c.closedReason == ClosedReason.notSaved)
              TextButton(
                onPressed: () async {
                  try {
                    await ref
                        .read(jobRepositoryProvider)
                        .addFavorite(c.other.id);
                    ref.invalidate(favoritesProvider);
                    ref.invalidate(chatControllerProvider(c.id));
                  } catch (e) {
                    if (context.mounted) context.showError(e);
                  }
                },
                child: Text(tr('Save again')),
              ),
          ],
        ),
      ),
    );
  }
}

enum _MenuChoice { job, mute, block, report }

class _ChatMenu extends ConsumerWidget {
  const _ChatMenu({required this.conversation});

  final Conversation conversation;

  Future<void> _choose(
    BuildContext context,
    WidgetRef ref,
    _MenuChoice choice,
  ) async {
    final c = conversation;
    final controller = ref.read(chatControllerProvider(c.id).notifier);
    try {
      switch (choice) {
        case _MenuChoice.job:
          context.push('/jobs/${c.jobId}');
        case _MenuChoice.mute:
          await controller.setMuted(!c.muted);
          if (context.mounted) {
            context.showMessage(
              c.muted
                  ? tr('Notifications for this chat are on.')
                  : tr('You will not be notified about this chat.'),
            );
          }
        case _MenuChoice.block:
          if (!c.blocked) {
            final sure = await context.confirm(
              title: tr('Block {0}?', [chatName(c)]),
              message: tr(
                'Neither of you can message the other, and they will not be '
                'offered your jobs, or you theirs. A job already under way '
                'carries on. You can unblock them later.',
              ),
              action: tr('Block'),
              destructive: true,
            );
            if (!sure) return;
          }
          await controller.setBlocked(!c.blocked);
        case _MenuChoice.report:
          if (context.mounted) await showReportSheet(context, c.jobId);
      }
    } catch (error) {
      if (context.mounted) context.showError(error);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = conversation;
    return PopupMenuButton<_MenuChoice>(
      tooltip: tr('More'),
      onSelected: (choice) => _choose(context, ref, choice),
      itemBuilder: (_) => [
        if (!c.direct)
          PopupMenuItem(
            value: _MenuChoice.job,
            child: ListTile(
              leading: const Icon(Icons.work_outline_rounded),
              title: Text(tr('View job')),
            ),
          ),
        PopupMenuItem(
          value: _MenuChoice.mute,
          child: ListTile(
            leading: Icon(
              c.muted
                  ? Icons.notifications_active_outlined
                  : Icons.notifications_off_outlined,
            ),
            title: Text(c.muted ? tr('Unmute') : tr('Mute notifications')),
          ),
        ),
        PopupMenuItem(
          value: _MenuChoice.block,
          child: ListTile(
            leading: const Icon(Icons.block_rounded),
            title: Text(c.blocked ? tr('Unblock') : tr('Block')),
          ),
        ),
        // A direct chat has no job to report; single messages can still be
        // reported from their own menu.
        if (!c.direct)
          PopupMenuItem(
            value: _MenuChoice.report,
            child: ListTile(
              leading: const Icon(Icons.flag_outlined),
              title: Text(tr('Report a problem')),
            ),
          ),
      ],
    );
  }
}

/// A row in the list: a message, or the date above a day's messages.
sealed class _Row {}

class _MessageRow extends _Row {
  _MessageRow(this.message, {this.lastInRun = true});
  final ChatMessage message;

  /// The last of a run of messages from one person.
  final bool lastInRun;
}

class _DayRow extends _Row {
  _DayRow(this.day);
  final DateTime day;
}

class _MessageList extends ConsumerStatefulWidget {
  const _MessageList({required this.chat});

  final ChatState chat;

  @override
  ConsumerState<_MessageList> createState() => _MessageListState();
}

class _MessageListState extends ConsumerState<_MessageList> {
  final _scroll = ScrollController();
  var _awayFromLatest = false;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      // The list is reversed, so 0 is the newest message.
      final away = _scroll.hasClients && _scroll.offset > 480;
      if (away != _awayFromLatest) setState(() => _awayFromLatest = away);
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  List<_Row> _rows() {
    final rows = <_Row>[];
    final messages = widget.chat.messages;
    DateTime? day;
    for (var i = 0; i < messages.length; i++) {
      final m = messages[i];
      if (day == null || !m.createdAt.isSameDayAs(day)) {
        day = m.createdAt;
        rows.add(_DayRow(day));
      }
      // Messages sent close together by one person read as one run, with
      // the tail only on the last.
      final next = i + 1 < messages.length ? messages[i + 1] : null;
      final last =
          next == null ||
          next.senderId != m.senderId ||
          next.kind == MessageKind.call ||
          m.kind == MessageKind.call ||
          !next.createdAt.isSameDayAs(m.createdAt) ||
          next.createdAt.difference(m.createdAt) > const Duration(minutes: 5);
      rows.add(_MessageRow(m, lastInRun: last));
    }
    return rows.reversed.toList();
  }

  @override
  Widget build(BuildContext context) {
    final chat = widget.chat;
    final c = chat.conversation;
    final controller = ref.read(chatControllerProvider(c.id).notifier);
    if (chat.messages.isEmpty) {
      return _Starters(
        conversation: c,
        onPick: (text) => controller.sendText(text).ignore(),
      );
    }
    final rows = _rows();
    final me = ref.watch(authControllerProvider).value?.id;
    final list = NotificationListener<ScrollNotification>(
      onNotification: (n) {
        // Older messages lie past the end of the reversed list.
        if (chat.hasMore && n.metrics.extentAfter < 400) {
          controller.loadOlder().ignore();
        }
        return false;
      },
      child: ListView.builder(
        controller: _scroll,
        reverse: true,
        padding: const EdgeInsets.fromLTRB(
          AppTheme.gapMd,
          AppTheme.gapSm,
          AppTheme.gapLg,
          AppTheme.gapLg,
        ),
        itemCount: rows.length + (chat.otherTyping ? 1 : 0) + 1,
        itemBuilder: (context, i) {
          if (chat.otherTyping) {
            if (i == 0) {
              return _Incoming(name: chatName(c), child: const _TypingDots());
            }
            i--;
          }
          if (i == rows.length) {
            return chat.hasMore
                ? const Padding(
                    padding: EdgeInsets.all(AppTheme.gapMd),
                    child: Center(
                      child: SizedBox.square(
                        dimension: 22,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    ),
                  )
                : const _SafetyNote();
          }
          return switch (rows[i]) {
            _DayRow(:final day) => _DayLabel(day: day),
            _MessageRow(:final message, :final lastInRun) => _Arrive(
              // The client id stays the same from sending to sent, so the
              // bubble is not animated twice.
              key: ValueKey(message.clientId ?? message.id),
              fresh:
                  DateTime.now().toUtc().difference(message.createdAt) <
                  const Duration(seconds: 6),
              child: _SwipeToReply(
                onReply: _canAnswer(c, message)
                    ? () => controller.replyTo(message)
                    : null,
                child: _withAvatar(
                  mine: message.senderId == me,
                  show: lastInRun,
                  call: message.kind == MessageKind.call,
                  name: chatName(c),
                  reacted: message.reactions.isNotEmpty && !message.deleted,
                  bubble: _Bubble(
                    message: message,
                    lastInRun: lastInRun,
                    mine: message.senderId == me,
                    conversation: c,
                    translation: chat.translations[message.id],
                  ),
                ),
              ),
            ),
          };
        },
      ),
    );
    return Stack(
      children: [
        list,
        Positioned(
          right: AppTheme.gapLg,
          bottom: AppTheme.gapLg,
          child: AnimatedScale(
            scale: _awayFromLatest ? 1 : 0,
            duration: const Duration(milliseconds: 160),
            child: Material(
              color: context.colors.surface,
              shape: const CircleBorder(),
              elevation: 3,
              shadowColor: Colors.black26,
              child: IconButton(
                tooltip: tr('Latest messages'),
                onPressed: () => _scroll.animateTo(
                  0,
                  duration: const Duration(milliseconds: 300),
                  curve: Curves.easeOutCubic,
                ),
                icon: Icon(
                  Icons.keyboard_arrow_down_rounded,
                  color: context.colors.primary,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  /// Incoming messages get the sender's avatar beside the last of a run, and
  /// space for it beside the rest, so a run lines up.
  Widget _withAvatar({
    required bool mine,
    required bool show,
    required bool call,
    required String name,
    required bool reacted,
    required Widget bubble,
  }) {
    if (mine || call) return bubble;
    return _Incoming(
      name: name,
      showAvatar: show,
      // The avatar lines up with the bubble, not the reactions under it.
      lift: reacted ? _chipHeight : 0,
      child: bubble,
    );
  }
}

/// Whether a message can be replied to or reacted to.
bool _canAnswer(Conversation c, ChatMessage m) =>
    c.canSend &&
    m.state == SendState.sent &&
    !m.deleted &&
    m.kind != MessageKind.call;

/// Dragging a message to the right starts a reply to it.
class _SwipeToReply extends StatefulWidget {
  const _SwipeToReply({required this.child, this.onReply});

  final Widget child;
  final VoidCallback? onReply;

  @override
  State<_SwipeToReply> createState() => _SwipeToReplyState();
}

class _SwipeToReplyState extends State<_SwipeToReply> {
  static const _reach = 56.0;
  var _dx = 0.0;
  var _dragging = false;

  bool get _armed => _dx >= _reach;

  void _release() {
    if (_armed) widget.onReply?.call();
    setState(() {
      _dx = 0;
      _dragging = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (widget.onReply == null) return widget.child;
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onHorizontalDragStart: (_) => setState(() => _dragging = true),
      onHorizontalDragUpdate: (d) {
        final wasArmed = _armed;
        setState(() => _dx = (_dx + d.delta.dx).clamp(0, _reach + 24));
        if (_armed && !wasArmed) HapticFeedback.selectionClick();
      },
      onHorizontalDragEnd: (_) => _release(),
      onHorizontalDragCancel: _release,
      child: Stack(
        children: [
          Positioned(
            left: 0,
            top: 0,
            bottom: 0,
            child: Center(
              child: Opacity(
                opacity: (_dx / _reach).clamp(0, 1),
                child: Icon(
                  Icons.reply_rounded,
                  color: _armed
                      ? context.colors.primary
                      : context.palette.muted,
                ),
              ),
            ),
          ),
          AnimatedContainer(
            duration: _dragging
                ? Duration.zero
                : const Duration(milliseconds: 180),
            curve: Curves.easeOutCubic,
            transform: Matrix4.translationValues(_dx, 0, 0),
            child: widget.child,
          ),
        ],
      ),
    );
  }
}

/// The message a reply answers, shown in the reply and above the message box.
class _QuoteBlock extends StatelessWidget {
  const _QuoteBlock({
    required this.quote,
    required this.author,
    this.onMyBubble = false,
  });

  final ChatQuote quote;
  final String author;

  /// Inside one of this person's own coloured bubbles.
  final bool onMyBubble;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final accent = onMyBubble ? colors.onPrimary : colors.primary;
    final foreground = onMyBubble
        ? colors.onPrimary.withValues(alpha: 0.85)
        : context.palette.muted;
    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: ColoredBox(
        color: onMyBubble
            ? Colors.white.withValues(alpha: 0.16)
            : context.palette.page,
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(width: 3, color: accent),
              Flexible(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(8, 5, 10, 6),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        author,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.text.labelMedium!.copyWith(
                          color: accent,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (quote.kind != MessageKind.text &&
                              !quote.deleted) ...[
                            Icon(
                              kindIcon(quote.kind),
                              size: 14,
                              color: foreground,
                            ),
                            const SizedBox(width: 4),
                          ],
                          Flexible(
                            child: Text(
                              summaryLine(
                                quote.kind,
                                quote.text,
                                deleted: quote.deleted,
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: context.text.bodySmall!.copyWith(
                                color: foreground,
                                fontStyle: quote.deleted
                                    ? FontStyle.italic
                                    : null,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Room taken under a bubble by its reactions.
const _chipHeight = 24.0;

/// Reactions under a message, such as "👍 ❤️".
class _ReactionChip extends StatelessWidget {
  const _ReactionChip({required this.reactions, required this.onTap});

  final Map<String, String> reactions;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final counts = <String, int>{};
    for (final e in reactions.values) {
      counts[e] = (counts[e] ?? 0) + 1;
    }
    final label = [
      for (final e in counts.entries)
        e.value > 1 ? '${e.key} ${e.value}' : e.key,
    ].join(' ');
    return Semantics(
      button: true,
      label: tr('Reactions: {0}', [label]),
      child: Material(
        color: context.colors.surface,
        shape: StadiumBorder(side: BorderSide(color: context.palette.line)),
        elevation: 1,
        shadowColor: Colors.black26,
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
            child: ExcludeSemantics(
              child: Text(label, style: const TextStyle(fontSize: 14)),
            ),
          ),
        ),
      ),
    );
  }
}

/// An incoming row: a small avatar column, then the message.
class _Incoming extends StatelessWidget {
  const _Incoming({
    required this.name,
    required this.child,
    this.showAvatar = true,
    this.lift = 0,
  });

  final String name;
  final Widget child;
  final bool showAvatar;
  final double lift;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Padding(
          padding: EdgeInsets.only(bottom: AppTheme.gapMd + lift),
          child: SizedBox(
            width: 28,
            child: showAvatar ? PersonAvatar(name: name, size: 28) : null,
          ),
        ),
        const SizedBox(width: AppTheme.gapSm),
        Expanded(child: child),
      ],
    );
  }
}

/// New messages slide up into place; older ones appear as they are.
class _Arrive extends StatelessWidget {
  const _Arrive({required this.fresh, required this.child, super.key});

  final bool fresh;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (!fresh) return child;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
      builder: (context, t, child) => Opacity(
        opacity: t,
        child: Transform.translate(
          offset: Offset(0, 14 * (1 - t)),
          child: child,
        ),
      ),
      child: child,
    );
  }
}

/// At the top of every chat: why numbers are hidden.
class _SafetyNote extends StatelessWidget {
  const _SafetyNote();

  @override
  Widget build(BuildContext context) {
    final tone = context.palette.tone(Tone.warning);
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppTheme.gapXl,
        AppTheme.gapMd,
        AppTheme.gapXl,
        AppTheme.gapSm,
      ),
      child: Container(
        padding: const EdgeInsets.all(AppTheme.gapMd),
        decoration: BoxDecoration(
          color: tone.background,
          borderRadius: BorderRadius.circular(AppTheme.radiusMd),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.lock_outline_rounded, size: 16, color: tone.foreground),
            const SizedBox(width: AppTheme.gapSm),
            Expanded(
              child: Text(
                tr(
                  'Phone numbers and emails are hidden in chat to keep you '
                  'both safe. Use the call button to talk.',
                ),
                style: context.text.bodySmall!.copyWith(color: tone.foreground),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// An empty chat: a friendly start, with ready-made first messages.
class _Starters extends StatelessWidget {
  const _Starters({required this.conversation, required this.onPick});

  final Conversation conversation;
  final ValueChanged<String> onPick;

  @override
  Widget build(BuildContext context) {
    final c = conversation;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AppTheme.gapXl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            PersonAvatar(name: chatName(c), size: 72, online: c.otherOnline),
            const SizedBox(height: AppTheme.gapMd),
            Text(
              tr('Say hello to {0}', [chatName(c)]),
              textAlign: TextAlign.center,
              style: context.text.titleLarge,
            ),
            const SizedBox(height: AppTheme.gapXs),
            Text(
              c.iAmProvider
                  ? tr('Ask about the job, or say when you can come.')
                  : tr('Share gate codes, directions or arrival times.'),
              textAlign: TextAlign.center,
              style: context.text.bodyMedium!.copyWith(
                color: context.palette.muted,
              ),
            ),
            if (c.canSend) ...[
              const SizedBox(height: AppTheme.gapLg),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: AppTheme.gapSm,
                runSpacing: AppTheme.gapSm,
                children: [
                  for (final text in starterMessages(
                    provider: c.iAmProvider,
                    direct: c.direct,
                  ))
                    ActionChip(
                      label: Text(text),
                      onPressed: () => onPick(text),
                    ),
                ],
              ),
            ],
            const SizedBox(height: AppTheme.gapLg),
            const _SafetyNote(),
          ],
        ),
      ),
    );
  }
}

class _DayLabel extends StatelessWidget {
  const _DayLabel({required this.day});

  final DateTime day;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final label = day.isSameDayAs(now)
        ? tr('Today')
        : day.isYesterdayOf(now)
        ? tr('Yesterday')
        : day.shortDate;
    Widget line() => Expanded(child: Divider(color: context.palette.line));
    return Padding(
      padding: const EdgeInsets.symmetric(
        vertical: AppTheme.gapMd,
        horizontal: AppTheme.gapXl,
      ),
      child: Row(
        children: [
          line(),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppTheme.gapMd),
            child: Text(
              label,
              style: context.text.labelSmall!.copyWith(
                color: context.palette.muted,
                letterSpacing: 0.3,
              ),
            ),
          ),
          line(),
        ],
      ),
    );
  }
}

/// Incoming bubbles sit on a soft shadow rather than an outline.
List<BoxShadow> _bubbleShadow(BuildContext context) => [
  BoxShadow(
    color: Colors.black.withValues(alpha: 0.06),
    blurRadius: 2,
    offset: const Offset(0, 1),
  ),
];

/// Bubble corners: round, except a small tail on the sender's side at the
/// end of a run.
BorderRadius _bubbleRadius({required bool mine, required bool tail}) {
  const big = Radius.circular(18);
  const small = Radius.circular(6);
  return BorderRadius.only(
    topLeft: big,
    topRight: big,
    bottomLeft: !mine && tail ? small : big,
    bottomRight: mine && tail ? small : big,
  );
}

/// The other person's typing, as a chat bubble of bouncing dots.
class _TypingDots extends StatelessWidget {
  const _TypingDots();

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Semantics(
        label: tr('typing…'),
        child: Reveal(
          offset: 10,
          child: Container(
            margin: const EdgeInsets.only(bottom: AppTheme.gapSm),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: context.colors.surface,
              boxShadow: _bubbleShadow(context),
              borderRadius: _bubbleRadius(mine: false, tail: true),
            ),
            child: TypingDots(color: context.palette.muted),
          ),
        ),
      ),
    );
  }
}

String _clock(DateTime t) {
  final local = t.toLocal();
  return '${local.hour.toString().padLeft(2, '0')}:'
      '${local.minute.toString().padLeft(2, '0')}';
}

class _Bubble extends ConsumerWidget {
  const _Bubble({
    required this.message,
    required this.mine,
    required this.conversation,
    required this.translation,
    this.lastInRun = true,
  });

  final ChatMessage message;
  final bool mine;
  final bool lastInRun;
  final Conversation conversation;
  final String? translation;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final m = message;
    final colors = context.colors;
    final foreground = mine ? colors.onPrimary : colors.onSurface;
    final faint = foreground.withValues(alpha: 0.72);

    if (m.kind == MessageKind.call && !m.deleted) {
      return _CallRow(message: m, mine: mine);
    }

    final me = ref.watch(authControllerProvider).value?.id;
    final reacted = m.reactions.isNotEmpty && !m.deleted;
    final seen =
        conversation.otherReadAt != null &&
        !conversation.otherReadAt!.isBefore(m.createdAt);
    // Photos and maps fill the bubble edge to edge.
    final media =
        !m.deleted &&
        (m.kind == MessageKind.photo ||
            (m.kind == MessageKind.location && m.location != null));
    final body = m.deleted
        ? Text(
            mine
                ? tr('You deleted this message')
                : tr('This message was deleted'),
            style: context.text.bodyMedium!.copyWith(
              color: faint,
              fontStyle: FontStyle.italic,
            ),
          )
        : Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (m.replyTo != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: _QuoteBlock(
                    quote: m.replyTo!,
                    author: m.replyTo!.senderId == me
                        ? tr('You')
                        : chatName(conversation),
                    onMyBubble: mine,
                  ),
                ),
              if (m.kind == MessageKind.photo) ...[
                ChatPhoto(message: m),
                if (m.body.isNotEmpty) const SizedBox(height: AppTheme.gapXs),
              ],
              if (m.kind == MessageKind.voice)
                VoiceNote(message: m, color: foreground),
              if (m.kind == MessageKind.location && m.location != null)
                LocationCard(point: m.location!, color: foreground),
              if (m.body.isNotEmpty)
                Padding(
                  padding: media
                      ? const EdgeInsets.fromLTRB(8, 6, 8, 0)
                      : EdgeInsets.zero,
                  child: Text(
                    translation ?? m.body,
                    style: context.text.bodyLarge!.copyWith(
                      color: foreground,
                      height: 1.38,
                    ),
                  ),
                ),
              if (translation != null)
                GestureDetector(
                  onTap: () => ref
                      .read(chatControllerProvider(conversation.id).notifier)
                      .showOriginal(m),
                  child: Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      tr('Translated · Show original'),
                      style: context.text.labelSmall!.copyWith(
                        color: faint,
                        decoration: TextDecoration.underline,
                        decorationColor: faint,
                      ),
                    ),
                  ),
                ),
            ],
          );

    final gapBelow = lastInRun ? AppTheme.gapMd : 3.0;
    final bubble = GestureDetector(
      onLongPress: () => _showActions(context, ref),
      onTap: m.state == SendState.failed
          ? () => _showActions(context, ref)
          : null,
      child: Container(
        constraints: BoxConstraints(
          maxWidth: (MediaQuery.sizeOf(context).width * 0.76).clamp(0, 480),
        ),
        margin: EdgeInsets.only(bottom: reacted ? 0 : gapBelow),
        padding: media
            ? const EdgeInsets.all(4)
            : const EdgeInsets.fromLTRB(14, 9, 12, 7),
        decoration: BoxDecoration(
          color: mine ? colors.primary : colors.surface,
          // A gentle top-to-bottom shade gives sent messages some depth.
          gradient: mine
              ? LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    context.palette.bubbleStart,
                    context.palette.bubbleEnd,
                  ],
                )
              : null,
          boxShadow: mine ? null : _bubbleShadow(context),
          borderRadius: _bubbleRadius(mine: mine, tail: lastInRun),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          mainAxisSize: MainAxisSize.min,
          children: [
            body,
            const SizedBox(height: 2),
            Padding(
              padding: media
                  ? const EdgeInsets.fromLTRB(8, 0, 8, 4)
                  : EdgeInsets.zero,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (m.masked && !m.deleted) ...[
                    Tooltip(
                      message: tr('Phone numbers and emails are hidden'),
                      child: Icon(
                        Icons.shield_outlined,
                        size: 13,
                        color: faint,
                      ),
                    ),
                    const SizedBox(width: AppTheme.gapXs),
                  ],
                  if (m.editedAt != null && !m.deleted) ...[
                    Text(
                      tr('Edited'),
                      style: context.text.labelSmall!.copyWith(color: faint),
                    ),
                    const SizedBox(width: AppTheme.gapXs),
                  ],
                  Text(
                    _clock(m.createdAt),
                    style: context.text.labelSmall!.copyWith(
                      color: faint,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  if (mine) ...[
                    const SizedBox(width: 3),
                    _Tick(state: m.state, seen: seen, color: faint),
                  ],
                ],
              ),
            ),
            if (m.state == SendState.failed)
              Text(
                tr('Not sent. Tap to try again.'),
                style: context.text.labelSmall!.copyWith(
                  color: mine ? colors.onPrimary : colors.error,
                  fontWeight: FontWeight.w700,
                ),
              ),
          ],
        ),
      ),
    );

    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: !reacted
          ? bubble
          : Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: mine
                  ? CrossAxisAlignment.end
                  : CrossAxisAlignment.start,
              children: [
                bubble,
                // The chip tucks up under the bubble's lower edge.
                Container(
                  height: _chipHeight,
                  margin: EdgeInsets.only(bottom: gapBelow),
                  alignment: mine ? Alignment.topRight : Alignment.topLeft,
                  child: Transform.translate(
                    offset: Offset(mine ? -10 : 10, -6),
                    child: _ReactionChip(
                      reactions: m.reactions,
                      onTap: () => _showActions(context, ref),
                    ),
                  ),
                ),
              ],
            ),
    );
  }

  Future<void> _showActions(BuildContext context, WidgetRef ref) async {
    final m = message;
    final controller = ref.read(
      chatControllerProvider(conversation.id).notifier,
    );
    final settings = ref.read(chatSettingsProvider).value;
    final window = Duration(seconds: settings?.editWindowSeconds ?? 300);
    final changeable =
        mine &&
        !m.deleted &&
        m.state == SendState.sent &&
        DateTime.now().toUtc().difference(m.createdAt) < window;
    final hasText = m.body.isNotEmpty && !m.deleted;
    final target = appLanguage == AppLanguage.nepali ? 'ne' : 'en';
    final canAnswer = _canAnswer(conversation, m);
    final me = ref.read(authControllerProvider).value?.id;
    final myReaction = m.reactions[me];

    final actions = <(IconData, String, Future<void> Function())>[
      if (canAnswer)
        (Icons.reply_rounded, tr('Reply'), () async => controller.replyTo(m)),
      if (m.state == SendState.failed) ...[
        (
          Icons.refresh_rounded,
          tr('Try again'),
          () async => controller.retry(m),
        ),
        (
          Icons.delete_outline_rounded,
          tr('Remove'),
          () async => controller.discard(m),
        ),
      ],
      if (hasText && m.state == SendState.sent)
        (
          Icons.copy_rounded,
          tr('Copy text'),
          () async {
            await Clipboard.setData(ClipboardData(text: translation ?? m.body));
            if (context.mounted) context.showMessage(tr('Copied'));
          },
        ),
      if (hasText &&
          !mine &&
          translation == null &&
          (settings?.translation ?? false))
        (
          Icons.translate_rounded,
          tr('Translate'),
          () async => controller.translate(m, target),
        ),
      if (changeable &&
          (m.kind == MessageKind.text || m.kind == MessageKind.photo))
        (
          Icons.edit_outlined,
          tr('Edit'),
          () async {
            final text = await context.askForText(
              title: tr('Edit message'),
              message: tr(
                'You can change a message for 5 minutes after sending it.',
              ),
              label: tr('Message'),
              action: tr('Save'),
              initial: m.body,
            );
            if (text != null && text != m.body) await controller.edit(m, text);
          },
        ),
      if (changeable)
        (
          Icons.delete_outline_rounded,
          tr('Delete'),
          () async {
            final sure = await context.confirm(
              title: tr('Delete this message?'),
              message: tr(
                'It is removed for both of you. Our team can still see it if '
                'there is a dispute.',
              ),
              action: tr('Delete'),
              destructive: true,
            );
            if (sure) await controller.delete(m);
          },
        ),
      if (!mine && m.state == SendState.sent)
        (
          Icons.flag_outlined,
          tr('Report message'),
          () => showMessageReportSheet(
            context,
            (reason, details) => controller.report(m, reason, details),
          ),
        ),
    ];
    if (actions.isEmpty) return;
    final reactions =
        ref.read(chatSettingsProvider).value?.reactions ?? defaultReactions;

    // An int picks an action; a string picks a reaction.
    final chosen = await showGlassSheet<Object>(
      context: context,
      showDragHandle: true,
      builder: (sheet) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (canAnswer)
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppTheme.gapMd,
                  0,
                  AppTheme.gapMd,
                  AppTheme.gapSm,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    for (final emoji in reactions)
                      Semantics(
                        button: true,
                        selected: emoji == myReaction,
                        label: tr('React with {0}', [emoji]),
                        child: InkWell(
                          customBorder: const CircleBorder(),
                          onTap: () => Navigator.pop(sheet, emoji),
                          child: Ink(
                            width: 46,
                            height: 46,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: emoji == myReaction
                                  ? context.colors.primary.withValues(
                                      alpha: 0.14,
                                    )
                                  : null,
                            ),
                            child: Center(
                              child: ExcludeSemantics(
                                child: Text(
                                  emoji,
                                  style: const TextStyle(fontSize: 26),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            for (var i = 0; i < actions.length; i++)
              ListTile(
                leading: Icon(actions[i].$1),
                title: Text(actions[i].$2),
                onTap: () => Navigator.pop(sheet, i),
              ),
          ],
        ),
      ),
    );
    try {
      switch (chosen) {
        case final String emoji:
          // Picking the same reaction again takes it away.
          await controller.react(m, emoji == myReaction ? null : emoji);
        case final int index:
          await actions[index].$3();
      }
    } catch (error) {
      if (context.mounted) context.showError(error);
    }
  }
}

class _Tick extends StatelessWidget {
  const _Tick({required this.state, required this.seen, required this.color});

  final SendState state;
  final bool seen;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final (icon, label) = switch (state) {
      SendState.sending => (Icons.schedule_rounded, tr('Sending')),
      SendState.failed => (Icons.error_outline_rounded, tr('Not sent')),
      SendState.sent when seen => (Icons.done_all_rounded, tr('Seen')),
      SendState.sent => (Icons.done_rounded, tr('Sent')),
    };
    // Each change of state pops in with a small bounce: sent, then seen.
    return Semantics(
      label: label,
      child: AnimatedSwitcher(
        duration: Motion.medium,
        switchInCurve: Curves.elasticOut,
        transitionBuilder: (child, animation) =>
            ScaleTransition(scale: animation, child: child),
        child: Icon(
          icon,
          key: ValueKey(icon),
          size: 14,
          color: seen && state == SendState.sent
              ? const Color(0xFF7FD3FF)
              : color,
        ),
      ),
    );
  }
}

class _CallRow extends StatelessWidget {
  const _CallRow({required this.message, required this.mine});

  final ChatMessage message;
  final bool mine;

  @override
  Widget build(BuildContext context) {
    final call = message.callInfo ?? const ChatCall();
    final missed = !call.answered;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppTheme.gapXs),
      child: Center(
        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: AppTheme.gapMd,
            vertical: AppTheme.gapXs + 2,
          ),
          decoration: BoxDecoration(
            color: context.palette.tone(Tone.neutral).background,
            borderRadius: BorderRadius.circular(99),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                missed
                    ? Icons.call_missed_rounded
                    : call.video
                    ? Icons.videocam_rounded
                    : Icons.call_rounded,
                size: 14,
                color: missed && !mine
                    ? context.colors.error
                    : context.palette.muted,
              ),
              const SizedBox(width: AppTheme.gapXs),
              Text(
                '${callLine(call, mine: mine)} · ${_clock(message.createdAt)}',
                style: context.text.labelSmall!.copyWith(
                  color: context.palette.muted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Composer extends ConsumerStatefulWidget {
  const _Composer({required this.conversation});

  final Conversation conversation;

  @override
  ConsumerState<_Composer> createState() => _ComposerState();
}

class _ComposerState extends ConsumerState<_Composer> {
  final _input = TextEditingController();
  final _focus = FocusNode();
  var _showReplies = false;
  VoiceRecorder? _recorder;
  Timer? _tick;
  var _busy = false;

  ChatController get _chat =>
      ref.read(chatControllerProvider(widget.conversation.id).notifier);

  @override
  void dispose() {
    _tick?.cancel();
    _recorder?.cancel().whenComplete(() => _recorder?.dispose());
    _input.dispose();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _run(Future<ChatMessage> Function() send) async {
    try {
      final sent = await send();
      if (sent.masked && mounted) {
        context.showMessage(
          tr(
            'Phone numbers and emails are hidden in chat to keep you both '
            'safe. Use the call button to talk.',
          ),
        );
      }
    } catch (error) {
      if (mounted) context.showError(error);
    }
  }

  void _sendText([String? quick]) {
    final body = (quick ?? _input.text).trim();
    if (body.isEmpty) return;
    if (quick == null) _input.clear();
    setState(() => _showReplies = false);
    _run(() => _chat.sendText(body));
  }

  Future<void> _attach() async {
    final choice = await showGlassSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (sheet) {
        Widget option(String key, IconData icon, String label, Color color) =>
            Expanded(
              child: InkWell(
                borderRadius: BorderRadius.circular(AppTheme.radiusMd),
                onTap: () => Navigator.pop(sheet, key),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: AppTheme.gapMd),
                  child: Column(
                    children: [
                      Container(
                        width: 56,
                        height: 56,
                        decoration: BoxDecoration(
                          color: color.withValues(alpha: 0.12),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(icon, color: color, size: 26),
                      ),
                      const SizedBox(height: AppTheme.gapSm),
                      Text(
                        label,
                        textAlign: TextAlign.center,
                        style: context.text.labelMedium,
                      ),
                    ],
                  ),
                ),
              ),
            );
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              AppTheme.gapLg,
              0,
              AppTheme.gapLg,
              AppTheme.gapLg,
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                option(
                  'gallery',
                  Icons.photo_library_rounded,
                  tr('Photo from gallery'),
                  const Color(0xFF7C3AED),
                ),
                option(
                  'camera',
                  Icons.photo_camera_rounded,
                  tr('Take a photo'),
                  const Color(0xFFDB2777),
                ),
                option(
                  'location',
                  Icons.location_on_rounded,
                  tr('Share my location'),
                  const Color(0xFF059669),
                ),
              ],
            ),
          ),
        );
      },
    );
    switch (choice) {
      case 'gallery' || 'camera':
        await _photo(
          choice == 'camera' ? ImageSource.camera : ImageSource.gallery,
        );
      case 'location':
        await _location();
    }
  }

  Future<void> _photo(ImageSource source) async {
    final XFile? file;
    try {
      file = await ImagePicker().pickImage(
        source: source,
        maxWidth: 1600,
        imageQuality: 80,
      );
    } catch (_) {
      if (mounted) context.showMessage(tr("We couldn't open your photos."));
      return;
    }
    if (file == null) return;
    final bytes = await file.readAsBytes();
    if (bytes.length > 5 << 20) {
      if (mounted) {
        context.showMessage(tr('Photos can be up to 5 MB. Try a smaller one.'));
      }
      return;
    }
    final caption = _input.text.trim();
    _input.clear();
    await _run(() => _chat.sendPhoto(bytes, caption: caption));
  }

  Future<void> _location() async {
    setState(() => _busy = true);
    try {
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        throw Exception('denied');
      }
      final p = await Geolocator.getCurrentPosition();
      await _run(() => _chat.sendLocation(p.latitude, p.longitude));
    } catch (_) {
      if (mounted) {
        context.showMessage(
          tr("We couldn't get your location. Check your location permission."),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _startRecording() async {
    final recorder = VoiceRecorder();
    final ok = await recorder.start().catchError((_) => false);
    if (!ok) {
      await recorder.dispose();
      if (mounted) {
        context.showMessage(tr('Allow the microphone to send voice messages.'));
      }
      return;
    }
    final max = Duration(
      seconds: ref.read(chatSettingsProvider).value?.maxVoiceSeconds ?? 120,
    );
    setState(() => _recorder = recorder);
    _tick = Timer.periodic(const Duration(milliseconds: 250), (_) {
      if (!mounted) return;
      if (recorder.elapsed >= max) {
        _stopRecording(send: true);
      } else {
        setState(() {});
      }
    });
  }

  Future<void> _stopRecording({required bool send}) async {
    final recorder = _recorder;
    if (recorder == null) return;
    _tick?.cancel();
    setState(() => _recorder = null);
    if (!send) {
      await recorder.cancel();
      await recorder.dispose();
      return;
    }
    final result = await recorder.stop();
    await recorder.dispose();
    if (result == null) {
      if (mounted) {
        context.showMessage(tr('Hold on a little longer to record.'));
      }
      return;
    }
    final (Uint8List bytes, int ms) = result;
    await _run(() => _chat.sendVoice(bytes, ms));
  }

  OutlineInputBorder _pill(Color color) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(24),
    borderSide: BorderSide(color: color),
  );

  @override
  Widget build(BuildContext context) {
    final c = widget.conversation;
    final recording = _recorder;
    final replying = ref.watch(
      chatControllerProvider(c.id).select((s) => s.value?.replyingTo),
    );
    // Choosing to reply puts the cursor in the message box.
    ref.listen(
      chatControllerProvider(c.id).select((s) => s.value?.replyingTo),
      (before, now) {
        if (now != null && now.id != before?.id) _focus.requestFocus();
      },
    );
    final me = ref.watch(authControllerProvider).value?.id;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: context.colors.surface,
        border: Border(top: BorderSide(color: context.palette.line)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(4, 8, 10, 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (replying != null && recording == null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 0, 0, 6),
                  child: Row(
                    children: [
                      Icon(
                        Icons.reply_rounded,
                        size: 20,
                        color: context.colors.primary,
                      ),
                      const SizedBox(width: AppTheme.gapSm),
                      Expanded(
                        child: _QuoteBlock(
                          quote: replying.quote,
                          author: replying.senderId == me
                              ? tr('Replying to yourself')
                              : tr('Replying to {0}', [chatName(c)]),
                        ),
                      ),
                      IconButton(
                        tooltip: tr('Cancel reply'),
                        onPressed: _chat.cancelReply,
                        icon: const Icon(Icons.close_rounded, size: 20),
                      ),
                    ],
                  ),
                ),
              if (_showReplies)
                SizedBox(
                  height: 48,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: [
                      for (final reply in quickReplies(provider: c.iAmProvider))
                        Padding(
                          padding: const EdgeInsets.only(right: AppTheme.gapSm),
                          child: ActionChip(
                            label: Text(reply),
                            onPressed: () => _sendText(reply),
                          ),
                        ),
                    ],
                  ),
                ),
              if (recording != null)
                Row(
                  children: [
                    IconButton(
                      tooltip: tr('Cancel'),
                      onPressed: () => _stopRecording(send: false),
                      icon: Icon(
                        Icons.delete_outline_rounded,
                        color: context.colors.error,
                      ),
                    ),
                    Icon(Icons.circle, size: 12, color: context.colors.error),
                    const SizedBox(width: AppTheme.gapSm),
                    Expanded(
                      child: Text(
                        tr('Recording {0}', [
                          durationLabel(recording.elapsed.inMilliseconds),
                        ]),
                        style: context.text.titleSmall,
                      ),
                    ),
                    IconButton.filled(
                      tooltip: tr('Send'),
                      onPressed: () => _stopRecording(send: true),
                      icon: const Icon(Icons.send_rounded),
                    ),
                  ],
                )
              else
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    IconButton(
                      tooltip: tr('Send a photo or location'),
                      onPressed: _busy ? null : _attach,
                      color: context.palette.muted,
                      icon: const Icon(Icons.add_rounded, size: 26),
                    ),
                    Expanded(
                      // A rounded field with quick replies tucked inside.
                      child: TextField(
                        controller: _input,
                        focusNode: _focus,
                        minLines: 1,
                        maxLines: 5,
                        maxLength: 1000,
                        textCapitalization: TextCapitalization.sentences,
                        style: context.text.bodyLarge,
                        decoration: InputDecoration(
                          hintText: tr('Write a message'),
                          counterText: '',
                          isDense: true,
                          filled: true,
                          fillColor: context.palette.page,
                          contentPadding: const EdgeInsets.fromLTRB(
                            16,
                            11,
                            4,
                            11,
                          ),
                          border: _pill(Colors.transparent),
                          enabledBorder: _pill(Colors.transparent),
                          focusedBorder: _pill(context.palette.line),
                          suffixIcon: IconButton(
                            tooltip: tr('Quick replies'),
                            isSelected: _showReplies,
                            color: context.palette.muted,
                            onPressed: () =>
                                setState(() => _showReplies = !_showReplies),
                            icon: const Icon(Icons.bolt_outlined, size: 22),
                            selectedIcon: Icon(
                              Icons.bolt_rounded,
                              size: 22,
                              color: context.colors.primary,
                            ),
                          ),
                        ),
                        onChanged: (_) {
                          setState(() {});
                          if (_input.text.isNotEmpty) _chat.typing();
                        },
                        onSubmitted: (_) => _sendText(),
                      ),
                    ),
                    const SizedBox(width: AppTheme.gapSm),
                    // One round button: microphone while empty, send once
                    // there is text.
                    IconButton.filled(
                      tooltip: _input.text.trim().isEmpty
                          ? tr('Record a voice message')
                          : tr('Send'),
                      onPressed: _input.text.trim().isEmpty
                          ? _startRecording
                          : _sendText,
                      style: IconButton.styleFrom(
                        fixedSize: const Size(46, 46),
                      ),
                      icon: Icon(
                        _input.text.trim().isEmpty
                            ? Icons.mic_rounded
                            : Icons.send_rounded,
                        size: 22,
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}
