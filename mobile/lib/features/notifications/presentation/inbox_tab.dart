import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/l10n/tr.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../core/extensions/date_extensions.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/async_list.dart';
import '../../../core/widgets/line_icon.dart';
import '../../../core/widgets/ui.dart';
import '../../home/data/account_api.dart';
import '../data/notification_repository.dart';
import '../domain/app_notification.dart';
import '../push.dart';

/// The bell in the top bar, with the number of unread updates.
class InboxButton extends ConsumerWidget {
  const InboxButton({this.label = false, super.key});

  /// Shows the word Inbox next to the bell, for wide screens.
  final bool label;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final unread = ref.watch(unreadCountProvider).value ?? 0;
    final icon = Badge.count(
      count: unread,
      isLabelVisible: unread > 0,
      child: const AppIcon(LineIcons.bell),
    );
    if (label) {
      return TextButton.icon(
        onPressed: () => context.push('/inbox'),
        icon: icon,
        label: Text(tr('Inbox')),
      );
    }
    return IconButton(
      tooltip: tr('Inbox'),
      onPressed: () => context.push('/inbox'),
      icon: icon,
    );
  }
}

/// Updates about jobs and payments, opened from the bell.
class InboxScreen extends ConsumerStatefulWidget {
  const InboxScreen({super.key});

  @override
  ConsumerState<InboxScreen> createState() => _InboxScreenState();
}

class _InboxScreenState extends ConsumerState<InboxScreen> {
  @override
  void initState() {
    super.initState();
    _markRead();
  }

  /// Opening the inbox counts as reading it. The list loads first, so the new
  /// ones still show as new during this visit.
  Future<void> _markRead() async {
    try {
      ref.invalidate(inboxProvider);
      await ref.read(inboxProvider.future);
      await ref.read(accountApiProvider).markRead();
    } catch (_) {
      // The badge simply stays until next time.
    }
    if (mounted) ref.invalidate(unreadCountProvider);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.palette.page,
      appBar: AppBar(title: Text(tr('Notifications'))),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 820),
          child: const InboxTab(),
        ),
      ),
    );
  }
}

class InboxTab extends ConsumerWidget {
  const InboxTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return AsyncListPage<AppNotification>(
      value: ref.watch(inboxProvider),
      onRefresh: () => ref.refresh(inboxProvider.future),
      empty: EmptyState(
        icon: Icons.notifications_none_rounded,
        title: tr('Nothing here yet'),
        message: tr('Updates about your jobs and payments will appear here.'),
      ),
      builder: (context, items) {
        final now = DateTime.now();
        final today = items.where((n) => n.createdAt.isSameDayAs(now)).toList();
        final earlier = items
            .where((n) => !n.createdAt.isSameDayAs(now))
            .toList();
        return [
          if (today.isNotEmpty) ...[
            SectionTitle(tr('Today')),
            _Group(items: today),
          ],
          if (earlier.isNotEmpty) ...[
            if (today.isNotEmpty) const SizedBox(height: AppTheme.gapXl),
            SectionTitle(tr('Earlier')),
            _Group(items: earlier),
          ],
        ];
      },
    );
  }
}

class _Group extends StatelessWidget {
  const _Group({required this.items});

  final List<AppNotification> items;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          for (var i = 0; i < items.length; i++) ...[
            if (i > 0) const Divider(indent: 70),
            NotificationRow(item: items[i]),
          ],
        ],
      ),
    );
  }
}

class NotificationRow extends StatelessWidget {
  const NotificationRow({required this.item, super.key});

  final AppNotification item;

  (IconData, Tone) get _look => switch (item.type) {
    'completion.confirm_needed' ||
    'completion.auto_release_warning' => (Icons.schedule_rounded, Tone.warning),
    'dispute.raised' => (Icons.gavel_rounded, Tone.danger),
    'job.cancelled' => (Icons.block_rounded, Tone.neutral),
    'job.completed' ||
    'escrow.resolved' => (Icons.check_circle_rounded, Tone.success),
    'bid.accepted' => (Icons.celebration_rounded, Tone.success),
    'bid.received' => (Icons.sell_rounded, Tone.brand),
    'chat.message' => (Icons.chat_bubble_outline_rounded, Tone.brand),
    'chat.call' => (Icons.call_outlined, Tone.brand),
    'provider.police' => (Icons.local_police_outlined, Tone.brand),
    'provider.selfie' => (Icons.face_retouching_natural_rounded, Tone.warning),
    'provider.verification' => (Icons.verified_user_outlined, Tone.brand),
    'provider.free' => (Icons.notifications_active_rounded, Tone.success),
    'repeat.posted' => (Icons.event_repeat_rounded, Tone.brand),
    'repeat.paused' => (Icons.event_busy_rounded, Tone.warning),
    _ => (Icons.work_outline_rounded, Tone.info),
  };

  /// Where tapping goes: the chat for messages and calls, else the job.
  String? get _target {
    final key = item.groupKey ?? '';
    for (final prefix in const ['chat:', 'call:']) {
      if (key.startsWith(prefix)) {
        return '/chats/${key.substring(prefix.length)}';
      }
    }
    if (checkNotices.contains(item.type)) return '/provider/verify';
    final screen = screenNotices[item.type];
    if (screen != null) return screen;
    return item.jobId == null ? null : '/jobs/${item.jobId}';
  }

  @override
  Widget build(BuildContext context) {
    final (icon, tone) = _look;
    final unread = item.readAt == null;
    final target = _target;
    return InkWell(
      onTap: target == null ? null : () => context.push(target),
      child: Padding(
        padding: const EdgeInsets.all(AppTheme.gapMd + 2),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            IconTile(icon: icon, tone: tone, size: 42),
            const SizedBox(width: AppTheme.gapMd),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      if (unread) ...[
                        Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: context.colors.primary,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: AppTheme.gapSm),
                      ],
                      Expanded(
                        child: Text(
                          tr(item.title),
                          style: context.text.titleSmall,
                        ),
                      ),
                      Text(
                        item.createdAt.timeAgo(),
                        style: context.text.labelSmall!.copyWith(
                          color: context.palette.muted,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    item.body,
                    style: context.text.bodySmall!.copyWith(
                      color: context.palette.muted,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
