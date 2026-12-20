import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/extensions/context_extensions.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/ui.dart';
import '../data/admin_api.dart';
import '../domain/admin_models.dart';
import 'admin_widgets.dart';
import 'withdrawals_page.dart';

/// What each checklist item asks the admin to confirm.
const checkItemText = {
  'face_matches': (
    'Face matches',
    'The person in the selfie is the person in the card photo.',
  ),
  'details_match': (
    'Details match',
    'Name, citizenship number, date of birth and district are exactly as on '
        'the card.',
  ),
  'card_genuine': (
    'Card is genuine',
    'Both sides are readable, uncut, and show no sign of editing.',
  ),
  'adult': (
    '18 or older',
    'The date of birth on the card shows they are at least 18.',
  ),
};

/// Common reasons, so rejections are specific and quick to send.
const _rejectReasons = [
  'The photo is blurred or too dark.',
  'The face in the selfie does not match the card.',
  'The details typed do not match the card.',
  'Part of the card is cut off or covered.',
  'The selfie does not show you holding the card.',
  'The date of birth shows you are under 18.',
];

/// A provider's identity check: the card details, the photos to compare,
/// warnings about the same card on other accounts, and the decision.
class IdentityPanel extends ConsumerWidget {
  const IdentityPanel({required this.detail, super.key});

  final UserDetail detail;

  Future<void> _approve(BuildContext context, WidgetRef ref) async {
    final items = detail.checkItems.isEmpty
        ? checkItemText.keys.toList()
        : detail.checkItems;
    final confirmed = await showDialog<List<String>>(
      context: context,
      builder: (_) => _ChecklistDialog(name: detail.user.label, items: items),
    );
    if (confirmed == null || !context.mounted) return;
    await _send(context, ref, approve: true, checklist: confirmed);
  }

  Future<void> _reject(BuildContext context, WidgetRef ref) async {
    final reason = await showDialog<String>(
      context: context,
      builder: (_) => const RejectReasonDialog(),
    );
    if (reason == null || !context.mounted) return;
    await _send(context, ref, approve: false, reason: reason);
  }

  Future<void> _send(
    BuildContext context,
    WidgetRef ref, {
    required bool approve,
    String reason = '',
    List<String> checklist = const [],
  }) async {
    final id = detail.user.id;
    try {
      await ref
          .read(adminApiProvider)
          .decideCheck(
            id,
            approve: approve,
            reason: reason,
            checklist: checklist,
          );
      ref.invalidate(adminUserProvider(id));
      ref.invalidate(overviewProvider);
      if (context.mounted) {
        context.showMessage(approve ? 'Approved and verified' : 'Rejected');
      }
    } catch (error) {
      if (context.mounted) context.showError(error);
    }
  }

  void _open(BuildContext context, AdminDocument d) =>
      openAdminDocument(context, d);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final u = detail.user;
    final muted = context.text.bodySmall!.copyWith(
      color: context.palette.muted,
    );
    final (status, tone) = switch (u.check) {
      'PENDING' => ('Waiting for your check', Tone.warning),
      'APPROVED' => ('Approved', Tone.success),
      'REJECTED' => ('Rejected', Tone.danger),
      _ when u.isVerified => ('Verified by hand, no documents', Tone.success),
      _ => ('Not sent yet', Tone.neutral),
    };
    final card = detail.card;
    // Police reports and fresh selfies have their own panels.
    final documents = detail.documents
        .where((d) => d.kind != 'police_clearance' && d.kind != 'selfie_check')
        .toList();
    final pending = u.check == 'PENDING';
    final required = {
      'citizenship_front',
      'citizenship_back',
      'selfie_with_card',
    };
    final missing = required.difference(
      detail.documents.map((d) => d.kind).toSet(),
    );
    return Panel(
      title: 'Identity check',
      trailing: Pill(label: status, tone: tone),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (detail.checkSubmittedAt != null)
            Text('Sent ${dateTime(detail.checkSubmittedAt!)}', style: muted),
          if (detail.checkReason.isNotEmpty)
            Text('Reason given: ${detail.checkReason}', style: muted),
          if (detail.identityMatches.isNotEmpty) ...[
            const SizedBox(height: AppTheme.gapMd),
            _Matches(rows: detail.identityMatches),
          ],
          if (card != null) ...[
            const SizedBox(height: AppTheme.gapMd),
            _CardDetails(card: card, accountName: u.name),
          ],
          const SizedBox(height: AppTheme.gapMd),
          if (documents.isEmpty)
            Text('No documents uploaded.', style: muted)
          else ...[
            Text(
              'Compare the card photo with the selfie. Tap a picture to zoom.',
              style: muted,
            ),
            const SizedBox(height: AppTheme.gapSm),
            Wrap(
              spacing: AppTheme.gapMd,
              runSpacing: AppTheme.gapMd,
              children: [
                for (final d in documents)
                  SizedBox(
                    width: d.order < 2 ? 280 : 200,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Material(
                          clipBehavior: Clip.antiAlias,
                          borderRadius: BorderRadius.circular(
                            AppTheme.radiusMd,
                          ),
                          child: InkWell(
                            onTap: d.isImage ? () => _open(context, d) : null,
                            child: AspectRatio(
                              aspectRatio: d.kind == 'selfie_with_card'
                                  ? 1
                                  : 1.58,
                              child: d.isImage
                                  ? AdminDocImage(id: d.id)
                                  : const IconTile(
                                      icon: Icons.picture_as_pdf_outlined,
                                    ),
                            ),
                          ),
                        ),
                        const SizedBox(height: AppTheme.gapXs),
                        Text(d.title, style: context.text.labelMedium),
                        Text(dateTime(d.createdAt), style: muted),
                      ],
                    ),
                  ),
              ],
            ),
          ],
          if (pending && missing.isNotEmpty) ...[
            const SizedBox(height: AppTheme.gapMd),
            InfoBanner(
              tone: Tone.warning,
              icon: Icons.warning_amber_rounded,
              title: 'Sent before the selfie was required',
              message:
                  'Missing: ${missing.join(', ')}. Reject and ask for the '
                  'missing photos.',
            ),
          ],
          if (u.check == 'APPROVED' && detail.checklist.isNotEmpty) ...[
            const SizedBox(height: AppTheme.gapMd),
            Text(
              'Confirmed at approval: '
              '${detail.checklist.map((c) => checkItemText[c]?.$1 ?? c).join(', ')}',
              style: muted,
            ),
          ],
          if (pending) ...[
            const SizedBox(height: AppTheme.gapLg),
            Wrap(
              spacing: AppTheme.gapSm,
              runSpacing: AppTheme.gapSm,
              children: [
                FilledButton.icon(
                  onPressed: missing.isEmpty
                      ? () => _approve(context, ref)
                      : null,
                  icon: const Icon(Icons.verified_rounded),
                  label: const Text('Approve'),
                ),
                OutlinedButton(
                  onPressed: () => _reject(context, ref),
                  child: const Text('Reject'),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// The typed card details, with the account name beside them so a mismatch
/// stands out.
class _CardDetails extends StatelessWidget {
  const _CardDetails({required this.card, required this.accountName});

  final CardInfo card;
  final String accountName;

  @override
  Widget build(BuildContext context) {
    String norm(String s) => s.toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
    final nameDiffers =
        accountName.isNotEmpty && norm(accountName) != norm(card.fullName);
    final rows = [
      ('Name on card', card.fullName),
      ('Citizenship number', card.number),
      ('Date of birth (BS)', card.dateOfBirth),
      ('Issued in', card.district),
      ('Name on account', accountName.isEmpty ? 'Not set' : accountName),
    ];
    return Container(
      padding: const EdgeInsets.all(AppTheme.gapMd),
      decoration: BoxDecoration(
        color: context.palette.page,
        borderRadius: BorderRadius.circular(AppTheme.radiusMd),
        border: Border.all(color: context.palette.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (label, value) in rows)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 170,
                    child: Text(
                      label,
                      style: context.text.bodySmall!.copyWith(
                        color: context.palette.muted,
                      ),
                    ),
                  ),
                  Expanded(child: Text(value, style: context.text.titleSmall)),
                ],
              ),
            ),
          if (nameDiffers) ...[
            const SizedBox(height: AppTheme.gapSm),
            Text(
              'The account name differs from the card. Check it is the same '
              'person, for example a shortened name.',
              style: context.text.bodySmall!.copyWith(
                color: context.palette.tone(Tone.warning).foreground,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Other accounts that gave the same citizenship number.
class _Matches extends StatelessWidget {
  const _Matches({required this.rows});

  final List<IdentityMatch> rows;

  @override
  Widget build(BuildContext context) {
    final verified = rows.any((r) => r.status == 'APPROVED');
    final tone = context.palette.tone(Tone.danger);
    return Container(
      padding: const EdgeInsets.all(AppTheme.gapMd),
      decoration: BoxDecoration(
        color: tone.background,
        borderRadius: BorderRadius.circular(AppTheme.radiusMd),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.copy_all_rounded, color: tone.foreground, size: 20),
              const SizedBox(width: AppTheme.gapSm),
              Expanded(
                child: Text(
                  rows.length == 1
                      ? 'This citizenship number is on 1 other account'
                      : 'This citizenship number is on ${rows.length} other accounts',
                  style: context.text.titleSmall!.copyWith(
                    color: tone.foreground,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppTheme.gapXs),
          Text(
            verified
                ? 'One of them is already verified, so this check cannot be '
                      'approved. Reject it unless the person explains.'
                : 'One person may have made two accounts, or someone is using '
                      'another person\'s card. Compare the selfies.',
            style: context.text.bodySmall!.copyWith(color: tone.foreground),
          ),
          for (final r in rows)
            TextButton(
              style: TextButton.styleFrom(
                alignment: Alignment.centerLeft,
                padding: EdgeInsets.zero,
              ),
              onPressed: () => context.push('/admin/people/${r.id}'),
              child: Text(
                '${r.name.isEmpty ? r.phone : '${r.name}, ${r.phone}'}'
                ' · ${r.status.isEmpty ? 'no check' : r.status.toLowerCase()}',
              ),
            ),
        ],
      ),
    );
  }
}

/// Approval only after the admin confirms every item.
class _ChecklistDialog extends StatefulWidget {
  const _ChecklistDialog({required this.name, required this.items});

  final String name;
  final List<String> items;

  @override
  State<_ChecklistDialog> createState() => _ChecklistDialogState();
}

class _ChecklistDialogState extends State<_ChecklistDialog> {
  final _ticked = <String>{};

  @override
  Widget build(BuildContext context) {
    final all = _ticked.length == widget.items.length;
    return AlertDialog(
      title: Text('Approve ${widget.name}?'),
      content: SizedBox(
        width: 460,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'They will be offered jobs in customers\' homes. Confirm each '
              'item; your answers are recorded in the audit log.',
            ),
            const SizedBox(height: AppTheme.gapSm),
            for (final item in widget.items)
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                value: _ticked.contains(item),
                onChanged: (on) => setState(
                  () => on == true ? _ticked.add(item) : _ticked.remove(item),
                ),
                title: Text(checkItemText[item]?.$1 ?? item),
                subtitle: Text(checkItemText[item]?.$2 ?? ''),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: all
              ? () => Navigator.pop(context, widget.items.toList())
              : null,
          child: const Text('Approve'),
        ),
      ],
    );
  }
}

/// Rejection with a specific reason the provider will see.
class RejectReasonDialog extends StatefulWidget {
  const RejectReasonDialog({
    this.title = 'Reject this check?',
    this.intro =
        'They see your reason and can send new documents. Pick one or '
        'write your own.',
    this.reasons = _rejectReasons,
    super.key,
  });

  final String title;
  final String intro;
  final List<String> reasons;

  @override
  State<RejectReasonDialog> createState() => _RejectReasonDialogState();
}

class _RejectReasonDialogState extends State<RejectReasonDialog> {
  final _text = TextEditingController();

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: SizedBox(
        width: 460,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(widget.intro),
            const SizedBox(height: AppTheme.gapMd),
            Wrap(
              spacing: AppTheme.gapSm,
              runSpacing: AppTheme.gapSm,
              children: [
                for (final r in widget.reasons)
                  ActionChip(
                    label: Text(r),
                    onPressed: () => setState(() => _text.text = r),
                  ),
              ],
            ),
            const SizedBox(height: AppTheme.gapMd),
            TextField(
              controller: _text,
              maxLines: 3,
              decoration: const InputDecoration(labelText: 'Reason'),
              onChanged: (_) => setState(() {}),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: context.colors.error),
          onPressed: _text.text.trim().isEmpty
              ? null
              : () => Navigator.pop(context, _text.text.trim()),
          child: const Text('Reject'),
        ),
      ],
    );
  }
}

class AdminDocImage extends ConsumerWidget {
  const AdminDocImage({required this.id, this.fit = BoxFit.cover, super.key});

  final String id;
  final BoxFit fit;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return switch (ref.watch(adminDocumentProvider(id))) {
      AsyncData(:final value) => Image.memory(value, fit: fit),
      AsyncError() => const Center(child: Icon(Icons.broken_image_outlined)),
      _ => ColoredBox(color: context.palette.skeleton),
    };
  }
}

/// A person's withdrawals, newest first.
class WithdrawalsPanel extends StatelessWidget {
  const WithdrawalsPanel({required this.rows, super.key});

  final List<WithdrawalRow> rows;

  @override
  Widget build(BuildContext context) {
    if (rows.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionTitle('Withdrawals'),
        for (final w in rows) WithdrawalCard(w: w, showPerson: false),
      ],
    );
  }
}

/// Shows a document full size, with zoom.
void openAdminDocument(BuildContext context, AdminDocument d) {
  showDialog<void>(
    context: context,
    builder: (_) => Dialog(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.all(AppTheme.gapLg),
            child: Text(d.title, style: context.text.titleMedium),
          ),
          Flexible(
            child: InteractiveViewer(
              maxScale: 5,
              child: AdminDocImage(id: d.id, fit: BoxFit.contain),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ],
      ),
    ),
  );
}
