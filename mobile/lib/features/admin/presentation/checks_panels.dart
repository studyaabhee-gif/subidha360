import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/extensions/context_extensions.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/ui.dart';
import '../data/admin_api.dart';
import '../domain/admin_models.dart';
import 'admin_widgets.dart';
import 'download.dart';
import 'identity_panel.dart';

const _policeReasons = [
  'The report is more than a year old.',
  'The report is blurred or cut off.',
  'The name on the report does not match the citizenship card.',
  'This is not a police clearance report from Nepal Police.',
];

const _selfieReasons = [
  'The photo is blurred or too dark.',
  'Your face is covered or not fully in view.',
  'This is not the same person as on the citizenship card.',
  'This is a photo of a photo or a screen.',
];

String _day(DateTime t) => dateTime(t).split(',').first;

/// Runs an admin decision, then reloads the person and the overview.
Future<void> _decide(
  BuildContext context,
  WidgetRef ref,
  String userId,
  Future<void> Function(AdminApi api) action,
  String done,
) async {
  try {
    await action(ref.read(adminApiProvider));
    ref.invalidate(adminUserProvider(userId));
    ref.invalidate(overviewProvider);
    if (context.mounted) context.showMessage(done);
  } catch (error) {
    if (context.mounted) context.showError(error);
  }
}

/// A document thumbnail that opens full size, or downloads a PDF.
class _Doc extends ConsumerWidget {
  const _Doc({required this.doc, required this.width, this.square = false});

  final AdminDocument doc;
  final double width;
  final bool square;

  Future<void> _download(BuildContext context, WidgetRef ref) async {
    try {
      final bytes = await ref.read(adminDocumentProvider(doc.id).future);
      if (!saveBytesFile(
            '${doc.kind}-${shortId(doc.id)}.pdf',
            bytes,
            doc.type,
          ) &&
          context.mounted) {
        context.showMessage('Open the website to download documents.');
      }
    } catch (error) {
      if (context.mounted) context.showError(error);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return SizedBox(
      width: width,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Material(
            clipBehavior: Clip.antiAlias,
            borderRadius: BorderRadius.circular(AppTheme.radiusMd),
            child: InkWell(
              onTap: doc.isImage
                  ? () => openAdminDocument(context, doc)
                  : () => _download(context, ref),
              child: AspectRatio(
                aspectRatio: square ? 1 : 1.58,
                child: doc.isImage
                    ? AdminDocImage(id: doc.id)
                    : const IconTile(icon: Icons.picture_as_pdf_outlined),
              ),
            ),
          ),
          const SizedBox(height: AppTheme.gapXs),
          Text(doc.title, style: context.text.labelMedium),
          Text(
            doc.isImage ? dateTime(doc.createdAt) : 'PDF · tap to download',
            style: context.text.bodySmall!.copyWith(
              color: context.palette.muted,
            ),
          ),
        ],
      ),
    );
  }
}

/// A provider's police clearance report: the document, how long the badge
/// lasts, and the decision with the date printed on the report.
class PolicePanel extends ConsumerWidget {
  const PolicePanel({required this.detail, super.key});

  final UserDetail detail;

  Future<void> _approve(BuildContext context, WidgetRef ref) async {
    final now = DateTime.now();
    final issued = await showDatePicker(
      context: context,
      helpText: 'Date printed on the report',
      firstDate: now.subtract(const Duration(days: 365)),
      lastDate: now,
      initialDate: now,
    );
    if (issued == null || !context.mounted) return;
    String two(int n) => n.toString().padLeft(2, '0');
    final date = '${issued.year}-${two(issued.month)}-${two(issued.day)}';
    await _decide(
      context,
      ref,
      detail.user.id,
      (api) => api.decidePolice(detail.user.id, approve: true, issuedOn: date),
      'Approved. The badge lasts a year from $date.',
    );
  }

  Future<void> _refuse(BuildContext context, WidgetRef ref) async {
    final reason = await showDialog<String>(
      context: context,
      builder: (_) => const RejectReasonDialog(
        title: 'Refuse this report?',
        intro: 'They see your reason and can upload a new report.',
        reasons: _policeReasons,
      ),
    );
    if (reason == null || !context.mounted) return;
    await _decide(
      context,
      ref,
      detail.user.id,
      (api) => api.decidePolice(detail.user.id, approve: false, reason: reason),
      'Refused',
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = detail.police;
    final doc = detail.documents
        .where((d) => d.kind == 'police_clearance')
        .firstOrNull;
    if (p == null && doc == null) return const SizedBox.shrink();
    final muted = context.text.bodySmall!.copyWith(
      color: context.palette.muted,
    );
    final until = p?.validUntil;
    final (status, tone) = switch (p?.status) {
      'PENDING' => ('Waiting for your check', Tone.warning),
      'REJECTED' => ('Refused', Tone.danger),
      'APPROVED' when p!.valid => ('Valid until ${_day(until!)}', Tone.success),
      'APPROVED' => ('Expired', Tone.neutral),
      _ => ('Not sent', Tone.neutral),
    };
    final pending = p?.status == 'PENDING';
    return Panel(
      title: 'Police clearance report',
      trailing: Pill(label: status, tone: tone),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (p?.submittedAt != null)
            Text('Sent ${dateTime(p!.submittedAt!)}', style: muted),
          if (p != null && p.issuedOn.isNotEmpty)
            Text('Last approved report dated ${p.issuedOn}', style: muted),
          if (p != null && p.status != 'APPROVED' && p.valid)
            Text(
              'The earlier report keeps the badge on until ${_day(until!)}.',
              style: muted,
            ),
          if (p != null && p.reason.isNotEmpty)
            Text('Reason given: ${p.reason}', style: muted),
          if (doc != null) ...[
            const SizedBox(height: AppTheme.gapMd),
            Align(
              alignment: Alignment.centerLeft,
              child: _Doc(doc: doc, width: 280),
            ),
          ],
          if (pending) ...[
            const SizedBox(height: AppTheme.gapMd),
            Text(
              'Check the name matches the citizenship card and note the date '
              'printed on the report. The badge lasts a year from that date.',
              style: muted,
            ),
            const SizedBox(height: AppTheme.gapMd),
            Wrap(
              spacing: AppTheme.gapSm,
              runSpacing: AppTheme.gapSm,
              children: [
                FilledButton.icon(
                  onPressed: () => _approve(context, ref),
                  icon: const Icon(Icons.local_police_outlined),
                  label: const Text('Approve with date'),
                ),
                OutlinedButton(
                  onPressed: () => _refuse(context, ref),
                  child: const Text('Refuse'),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// The occasional fresh selfie: compare it with the card and the selfie from
/// the identity check, then approve or refuse.
class SelfiePanel extends ConsumerWidget {
  const SelfiePanel({required this.detail, super.key});

  final UserDetail detail;

  Future<void> _approve(BuildContext context, WidgetRef ref) async {
    final yes = await context.confirm(
      title: 'Same person as on the card?',
      message: detail.selfie!.paused
          ? 'Their Verified badge comes back and they get jobs again.'
          : 'Their Verified badge stays on.',
      action: 'Approve',
    );
    if (!yes || !context.mounted) return;
    await _decide(
      context,
      ref,
      detail.user.id,
      (api) => api.decideSelfie(detail.user.id, approve: true),
      'Selfie approved',
    );
  }

  Future<void> _refuse(BuildContext context, WidgetRef ref) async {
    final reason = await showDialog<String>(
      context: context,
      builder: (_) => const RejectReasonDialog(
        title: 'Refuse this selfie?',
        intro:
            'Their Verified badge is paused until a new selfie passes. They '
            'see your reason. If someone else may be using the account, '
            'suspend it as well.',
        reasons: _selfieReasons,
      ),
    );
    if (reason == null || !context.mounted) return;
    await _decide(
      context,
      ref,
      detail.user.id,
      (api) => api.decideSelfie(detail.user.id, approve: false, reason: reason),
      'Refused. Their badge is paused.',
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = detail.selfie;
    if (s == null || (s.status.isEmpty && s.lastPassedAt == null)) {
      return const SizedBox.shrink();
    }
    final muted = context.text.bodySmall!.copyWith(
      color: context.palette.muted,
    );
    AdminDocument? find(String kind) =>
        detail.documents.where((d) => d.kind == kind).firstOrNull;
    final (status, tone) = switch (s.status) {
      'ASKED' => (
        s.dueBy == null ? 'Asked' : 'Asked, due ${_day(s.dueBy!)}',
        Tone.info,
      ),
      'PENDING' => ('Waiting for your check', Tone.warning),
      'REJECTED' => ('Refused', Tone.danger),
      _ => ('Passed ${_day(s.lastPassedAt!)}', Tone.success),
    };
    final pending = s.status == 'PENDING';
    final compare = [
      find('citizenship_front'),
      find('selfie_with_card'),
      find('selfie_check'),
    ].nonNulls;
    return Panel(
      title: 'Selfie check',
      trailing: Pill(label: status, tone: tone),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Verified providers are asked for a fresh selfie every three to '
            'four months, so nobody else works under their badge.',
            style: muted,
          ),
          if (s.paused) ...[
            const SizedBox(height: AppTheme.gapSm),
            const InfoBanner(
              tone: Tone.danger,
              icon: Icons.pause_circle_outline_rounded,
              title: 'Verified badge paused',
              message: 'They get no new jobs until a fresh selfie passes your check.',
            ),
          ],
          if (s.submittedAt != null)
            Text('Sent ${dateTime(s.submittedAt!)}', style: muted),
          if (s.reason.isNotEmpty)
            Text('Reason given: ${s.reason}', style: muted),
          if (pending) ...[
            const SizedBox(height: AppTheme.gapMd),
            Text(
              'Is the fresh selfie the same person as the card photo and the '
              'first selfie? Tap a picture to zoom.',
              style: muted,
            ),
            const SizedBox(height: AppTheme.gapSm),
            Wrap(
              spacing: AppTheme.gapMd,
              runSpacing: AppTheme.gapMd,
              children: [
                for (final d in compare)
                  _Doc(
                    doc: d,
                    width: d.kind == 'citizenship_front' ? 280 : 200,
                    square: d.kind != 'citizenship_front',
                  ),
              ],
            ),
            const SizedBox(height: AppTheme.gapLg),
            Wrap(
              spacing: AppTheme.gapSm,
              runSpacing: AppTheme.gapSm,
              children: [
                FilledButton.icon(
                  onPressed: () => _approve(context, ref),
                  icon: const Icon(Icons.face_retouching_natural_rounded),
                  label: const Text('Same person'),
                ),
                OutlinedButton(
                  onPressed: () => _refuse(context, ref),
                  child: const Text('Refuse'),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// What providers privately said about this person as a customer.
class CustomerRatingsPanel extends StatelessWidget {
  const CustomerRatingsPanel({required this.detail, super.key});

  final UserDetail detail;

  @override
  Widget build(BuildContext context) {
    final rows = detail.customerRatings;
    if (rows.isEmpty) return const SizedBox.shrink();
    final muted = context.text.bodySmall!.copyWith(
      color: context.palette.muted,
    );
    final problems = rows.where((r) => r.problem).length;
    final average = rows.fold(0, (n, r) => n + r.rating) / rows.length;
    return Panel(
      title: 'Private ratings from providers',
      trailing: Pill(
        label: problems == 0
            ? 'Average ${average.toStringAsFixed(1)} / 5'
            : '$problems with problems',
        tone: problems == 0 ? Tone.success : Tone.warning,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Providers rate customers after each job. The customer never sees '
            'these.',
            style: muted,
          ),
          for (final r in rows)
            ListTile(
              contentPadding: EdgeInsets.zero,
              onTap: () => context.push('/admin/jobs/${r.jobId}'),
              leading: Text(
                '${r.rating} / 5',
                style: context.text.titleMedium!.copyWith(
                  color: r.problem
                      ? context.palette.tone(Tone.danger).foreground
                      : null,
                ),
              ),
              title: Text(
                r.tags.isEmpty
                    ? 'No problems reported'
                    : r.tags
                          .map((t) => customerProblemLabels[t] ?? t)
                          .join(', '),
              ),
              subtitle: Text(
                [
                  '${r.provider.label} · ${dateTime(r.createdAt)}',
                  if (r.note.isNotEmpty) '"${r.note}"',
                ].join('\n'),
              ),
              trailing: const Icon(Icons.chevron_right_rounded),
            ),
        ],
      ),
    );
  }
}
