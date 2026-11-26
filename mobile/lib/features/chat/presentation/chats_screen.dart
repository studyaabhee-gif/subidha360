import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/extensions/context_extensions.dart';
import '../../../core/extensions/date_extensions.dart';
import '../../../core/l10n/tr.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/ui.dart';
import '../../catalog/data/catalog_repository.dart';
import '../../home/presentation/dashboard_widgets.dart' show initials;
import '../domain/chat_models.dart';
import '../providers/chat_providers.dart';
import 'chat_text.dart';

/// Every chat, latest first.
class ChatsScreen extends ConsumerWidget {
  const ChatsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final chats = ref.watch(conversationsProvider);
    return Scaffold(
      appBar: AppBar(title: Text(tr('Messages'))),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: switch (chats) {
            AsyncData(:final value) when value.isEmpty => EmptyState(
              icon: Icons.forum_outlined,
              title: tr('No chats yet'),
              message: tr(
                'Chats start from a job: ask a provider a question, or message '
                'the provider you hired.',
              ),
            ),
            AsyncData(:final value) => RefreshIndicator(
              onRefresh: () => ref.refresh(conversationsProvider.future),
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(vertical: AppTheme.gapSm),
                itemCount: value.length,
                separatorBuilder: (_, _) =>
                    Divider(height: 1, indent: 76, color: context.palette.line),
                itemBuilder: (_, i) => ConversationTile(conversation: value[i]),
              ),
            ),
            AsyncError(:final error) => EmptyState(
              icon: Icons.cloud_off_rounded,
              title: tr("Chats couldn't load"),
              message: ApiException.from(error).message,
              action: FilledButton(
                onPressed: () => ref.invalidate(conversationsProvider),
                child: Text(tr('Try again')),
              ),
            ),
            _ => const Center(child: CircularProgressIndicator()),
          },
        ),
      ),
    );
  }
}

class ConversationTile extends ConsumerWidget {
  const ConversationTile({required this.conversation, super.key});

  final Conversation conversation;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = conversation;
    final catalog = ref.watch(catalogProvider).value;
    final last = c.lastMessage;
    final mine = last != null && last.senderId != c.other.id;
    final unread = c.unread > 0;
    final muted = context.text.bodySmall!.copyWith(
      color: context.palette.muted,
    );
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(
        horizontal: AppTheme.gapLg,
        vertical: AppTheme.gapXs,
      ),
      onTap: () => context.push('/chats/${c.id}'),
      leading: CircleAvatar(
        radius: 24,
        backgroundColor: context.colors.primaryContainer,
        foregroundColor: context.colors.onPrimaryContainer,
        child: Text(initials(chatName(c))),
      ),
      title: Row(
        children: [
          Expanded(
            child: Text(
              chatName(c),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: context.text.titleSmall!.copyWith(
                fontWeight: unread ? FontWeight.w800 : FontWeight.w600,
              ),
            ),
          ),
          if (c.muted)
            Padding(
              padding: const EdgeInsets.only(left: 4),
              child: Icon(
                Icons.notifications_off_outlined,
                size: 16,
                color: context.palette.muted,
              ),
            ),
          if (last != null)
            Padding(
              padding: const EdgeInsets.only(left: AppTheme.gapSm),
              child: Text(
                last.at.timeAgo(),
                style: muted.copyWith(
                  color: unread ? context.colors.primary : null,
                  fontWeight: unread ? FontWeight.w700 : null,
                ),
              ),
            ),
        ],
      ),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            chatTitle(c, catalog),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: muted.copyWith(color: context.colors.primary),
          ),
          Row(
            children: [
              if (last != null && last.kind != MessageKind.text) ...[
                Icon(
                  kindIcon(last.kind),
                  size: 15,
                  color: context.palette.muted,
                ),
                const SizedBox(width: 4),
              ],
              Expanded(
                child: Text(
                  last == null
                      ? tr('No messages yet')
                      : previewLine(last, mine: mine),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: muted.copyWith(
                    color: unread ? context.colors.onSurface : null,
                    fontWeight: unread ? FontWeight.w600 : null,
                  ),
                ),
              ),
              if (unread)
                Badge.count(
                  count: c.unread,
                  backgroundColor: context.colors.primary,
                ),
              if (!c.canSend && !unread)
                Icon(
                  Icons.lock_outline_rounded,
                  size: 15,
                  color: context.palette.muted,
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// An icon that opens the chats, with the number of unread messages.
class ChatsButton extends ConsumerWidget {
  const ChatsButton({this.label = false, super.key});

  /// Shows the word Messages next to the icon, for wide screens.
  final bool label;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final unread = ref.watch(chatUnreadProvider).value?.total ?? 0;
    final icon = Badge.count(
      count: unread,
      isLabelVisible: unread > 0,
      child: const Icon(Icons.forum_outlined),
    );
    if (label) {
      return TextButton.icon(
        onPressed: () => context.push('/chats'),
        icon: icon,
        label: Text(tr('Messages')),
      );
    }
    return IconButton(
      tooltip: tr('Messages'),
      onPressed: () => context.push('/chats'),
      icon: icon,
    );
  }
}

/// A dashboard card when chats have unread messages. Shows nothing otherwise.
class UnreadChatsBanner extends ConsumerWidget {
  const UnreadChatsBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final unread = ref.watch(chatUnreadProvider).value?.total ?? 0;
    if (unread == 0) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: AppTheme.gapLg),
      child: AppCard(
        onTap: () => context.push('/chats'),
        child: Row(
          children: [
            const IconTile(icon: Icons.forum_outlined, tone: Tone.info),
            const SizedBox(width: AppTheme.gapMd),
            Expanded(
              child: Text(
                unread == 1
                    ? tr('You have 1 new message')
                    : tr('You have {0} new messages', [unread]),
                style: context.text.titleSmall,
              ),
            ),
            Icon(Icons.chevron_right_rounded, color: context.palette.muted),
          ],
        ),
      ),
    );
  }
}
