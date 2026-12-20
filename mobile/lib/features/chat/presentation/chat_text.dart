import 'package:flutter/material.dart';

import '../../../core/l10n/tr.dart';
import '../../catalog/domain/catalog.dart';
import '../../jobs/domain/categories.dart';
import '../domain/chat_models.dart';

/// What a chat is about, such as "Plumbing · Leaking tap".
String chatTitle(Conversation c, List<CatalogCategory>? catalog) {
  if (c.direct) {
    return c.iAmProvider ? tr('Direct message') : tr('Saved provider');
  }
  final category = categoryOf(c.categoryId).name;
  final service = c.serviceId.isEmpty
      ? null
      : catalog?.serviceById(c.serviceId)?.displayName;
  return service == null ? category : '$category · $service';
}

/// The other person's name, or a stand-in when they have not given one.
String chatName(Conversation c) {
  if (c.other.name.isNotEmpty) return c.other.name;
  return c.iAmProvider ? tr('Customer') : tr('Provider');
}

IconData kindIcon(String kind) => switch (kind) {
  MessageKind.photo => Icons.photo_outlined,
  MessageKind.voice => Icons.mic_none_rounded,
  MessageKind.location => Icons.place_outlined,
  MessageKind.call => Icons.call_outlined,
  _ => Icons.chat_bubble_outline_rounded,
};

/// A line for the chats list.
String previewLine(ChatPreview p, {required bool mine}) {
  final text = summaryLine(p.kind, p.text, deleted: p.deleted);
  return mine && !p.deleted ? tr('You: {0}', [text]) : text;
}

/// A message in a few words: its text, or what kind of thing it is.
String summaryLine(String kind, String text, {bool deleted = false}) {
  if (deleted) return tr('Message deleted');
  return switch (kind) {
    MessageKind.photo => text.isEmpty ? tr('Photo') : text,
    MessageKind.voice => tr('Voice message'),
    MessageKind.location => tr('Location'),
    MessageKind.call => tr('Call'),
    _ => text,
  };
}

/// Why nothing can be sent, shown where the message box would be.
String closedText(String reason) => switch (reason) {
  ClosedReason.otherProvider => tr(
    'The customer chose another provider, so this chat is closed.',
  ),
  ClosedReason.blockedByYou => tr(
    'You blocked this person. Unblock them to send messages.',
  ),
  ClosedReason.unavailable => tr("You can't send messages in this chat."),
  ClosedReason.notSaved => tr(
    'You removed this provider from your saved list. Save them again to '
    'send messages.',
  ),
  _ => tr('This job has finished, so messaging is closed.'),
};

/// First messages offered in an empty chat.
List<String> starterMessages({required bool provider, required bool direct}) =>
    provider
    ? [
        tr('Hello! I can help with this job.'),
        tr('When would suit you for a visit?'),
        tr('Could you send a photo of the problem?'),
      ]
    : direct
    ? [
        tr('Hello! Are you free this week?'),
        tr('I have another job for you.'),
        tr('Could you give me a price?'),
      ]
    : [
        tr('Hello! When can you come?'),
        tr('Is the price final, with parts?'),
        tr('Do you need anything from me?'),
      ];

/// One-tap replies that fit each side of a job.
List<String> quickReplies({required bool provider}) => provider
    ? [
        tr('On my way'),
        tr('Running 10 minutes late'),
        tr("I've arrived"),
        tr('The job is done. Please check and confirm.'),
        tr('What time suits you?'),
      ]
    : [
        tr('Okay, thank you'),
        tr('Where are you now?'),
        tr('The gate is open'),
        tr('Please call me through the app when you arrive'),
        tr('Can you bring the parts?'),
      ];

String callLine(ChatCall call, {required bool mine}) {
  if (!call.answered) {
    return mine ? tr('No answer') : tr('Missed call');
  }
  final minutes = call.durationS ~/ 60;
  final seconds = (call.durationS % 60).toString().padLeft(2, '0');
  return call.video
      ? tr('Video call · {0}', ['$minutes:$seconds'])
      : tr('Voice call · {0}', ['$minutes:$seconds']);
}

String durationLabel(int millis) {
  final total = (millis / 1000).round();
  return '${total ~/ 60}:${(total % 60).toString().padLeft(2, '0')}';
}
