import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/widgets/brand_refresh.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../core/extensions/date_extensions.dart';
import '../../../core/l10n/tr.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/line_icon.dart';
import '../../../core/widgets/ui.dart';
import '../../catalog/data/catalog_repository.dart';
import '../../jobs/domain/categories.dart';
import '../domain/chat_models.dart';
import '../providers/chat_providers.dart';
import 'chat_text.dart';
import 'chat_widgets.dart';

enum _Show { all, unread, jobs, saved }

/// Every chat, latest first, with search and quick filters.
class ChatsScreen extends ConsumerStatefulWidget {
  const ChatsScreen({super.key});

  @override
  ConsumerState<ChatsScreen> createState() => _ChatsScreenState();
}

class _ChatsScreenState extends ConsumerState<ChatsScreen> {
  final _search = TextEditingController();
  var _show = _Show.all;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  bool _keeps(Conversation c, String query) {
    final shown = switch (_show) {
      _Show.all => true,
      _Show.unread => c.unread > 0,
      _Show.jobs => !c.direct,
      _Show.saved => c.direct,
    };
    if (!shown) return false;
    if (query.isEmpty) return true;
    final catalog = ref.read(catalogProvider).value;
    final haystack = [
      chatName(c),
      chatTitle(c, catalog),
      c.lastMessage?.text ?? '',
    ].join(' ').toLowerCase();
    return haystack.contains(query);
  }

  @override
  Widget build(BuildContext context) {
    final chats = ref.watch(conversationsProvider);
    final query = _search.text.trim().toLowerCase();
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
            AsyncData(:final value) => Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppTheme.gapLg,
                    AppTheme.gapXs,
                    AppTheme.gapLg,
                    AppTheme.gapMd,
                  ),
                  child: Column(
                    children: [
                      TextField(
                        controller: _search,
                        onChanged: (_) => setState(() {}),
                        textInputAction: TextInputAction.search,
                        decoration: InputDecoration(
                          hintText: tr('Search messages'),
                          isDense: true,
                          prefixIcon: const Icon(Icons.search_rounded),
                          suffixIcon: _search.text.isEmpty
                              ? null
                              : IconButton(
                                  tooltip: tr('Clear'),
                                  onPressed: () =>
                                      setState(() => _search.clear()),
                                  icon: const Icon(Icons.close_rounded),
                                ),
                        ),
                      ),
                      const SizedBox(height: AppTheme.gapMd),
                      FilterRow(
                        labels: [
                          tr('All'),
                          value.any((c) => c.unread > 0)
                              ? tr('Unread · {0}', [
                                  value.where((c) => c.unread > 0).length,
                                ])
                              : tr('Unread'),
                          tr('Jobs'),
                          tr('Saved providers'),
                        ],
                        selected: _show.index,
                        onSelected: (i) =>
                            setState(() => _show = _Show.values[i]),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: Builder(
                    builder: (context) {
                      final shown = value
                          .where((c) => _keeps(c, query))
                          .toList();
                      if (shown.isEmpty) {
                        return EmptyState(
                          icon: Icons.search_off_rounded,
                          title: tr('No chats match'),
                          message: tr('Try another name or filter.'),
                        );
                      }
                      return BrandRefresh(
                        onRefresh: () =>
                            ref.refresh(conversationsProvider.future),
                        child: ListView.builder(
                          padding: const EdgeInsets.only(
                            bottom: AppTheme.gapLg,
                          ),
                          itemCount: shown.length,
                          itemBuilder: (_, i) =>
                              ConversationTile(conversation: shown[i]),
                        ),
                      );
                    },
                  ),
                ),
              ],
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
            _ => const Padding(
              padding: EdgeInsets.all(AppTheme.gapLg),
              child: SkeletonCards(count: 5),
            ),
          },
        ),
      ),
    );
  }
}

/// One chat in the list: who, what about, the latest message and how many
/// are unread.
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
    return InkWell(
      onTap: () => context.push('/chats/${c.id}'),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppTheme.gapLg,
          vertical: AppTheme.gapMd,
        ),
        child: Row(
          children: [
            PersonAvatar(
              name: chatName(c),
              size: 52,
              badge: c.direct
                  ? Icons.bookmark_rounded
                  : categoryOf(c.categoryId).icon,
            ),
            const SizedBox(width: AppTheme.gapMd),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          chatName(c),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: context.text.titleSmall!.copyWith(
                            fontSize: 15,
                            fontWeight: unread
                                ? FontWeight.w700
                                : FontWeight.w600,
                          ),
                        ),
                      ),
                      if (c.muted)
                        Padding(
                          padding: const EdgeInsets.only(left: 4),
                          child: Icon(
                            Icons.notifications_off_outlined,
                            size: 15,
                            color: context.palette.muted,
                          ),
                        ),
                      if (last != null)
                        Padding(
                          padding: const EdgeInsets.only(left: AppTheme.gapSm),
                          child: Text(
                            _when(last.at),
                            style: muted.copyWith(
                              fontSize: 11.5,
                              color: unread ? context.colors.primary : null,
                              fontWeight: unread ? FontWeight.w700 : null,
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 1),
                  Text(
                    chatTitle(c, catalog),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: muted.copyWith(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: context.colors.primary,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Row(
                    children: [
                      if (mine && last.kind == MessageKind.text) ...[
                        Icon(
                          Icons.done_all_rounded,
                          size: 15,
                          color:
                              c.otherReadAt != null &&
                                  !c.otherReadAt!.isBefore(last.at)
                              ? context.colors.primary
                              : context.palette.muted,
                        ),
                        const SizedBox(width: 3),
                      ],
                      if (last != null && last.kind != MessageKind.text) ...[
                        Icon(
                          kindIcon(last.kind),
                          size: 15,
                          color: context.palette.muted,
                        ),
                        const SizedBox(width: AppTheme.gapXs),
                      ],
                      Expanded(
                        child: Text(
                          last == null
                              ? tr('No messages yet')
                              : previewLine(last, mine: mine),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: muted.copyWith(
                            fontSize: 13.5,
                            color: unread ? context.colors.onSurface : null,
                            fontWeight: unread ? FontWeight.w600 : null,
                          ),
                        ),
                      ),
                      if (unread)
                        Container(
                          constraints: const BoxConstraints(minWidth: 20),
                          height: 20,
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: context.colors.primary,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            c.unread > 99 ? '99+' : '${c.unread}',
                            style: context.text.labelSmall!.copyWith(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        )
                      else if (!c.canSend)
                        Icon(
                          Icons.lock_outline_rounded,
                          size: 15,
                          color: context.palette.muted,
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Today shows the time, this week the day, older the date.
  String _when(DateTime at) {
    final local = at.toLocal();
    final now = DateTime.now();
    if (local.isSameDayAs(now)) {
      return '${local.hour.toString().padLeft(2, '0')}:'
          '${local.minute.toString().padLeft(2, '0')}';
    }
    if (local.isYesterdayOf(now)) return tr('Yesterday');
    return local.shortDate;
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
      child: const AppIcon(LineIcons.chat),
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
