import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/extensions/context_extensions.dart';
import '../../../core/extensions/date_extensions.dart';
import '../../../core/l10n/tr.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/ui.dart';
import '../../auth/providers/auth_controller.dart';
import '../data/provider_api.dart';
import '../domain/provider_models.dart';
import 'provider_widgets.dart';
import 'selfie_card.dart';

/// Lets a provider send their citizenship card, a selfie holding it, the card
/// details and any certificates for an identity check. Customers let
/// providers into their homes, so only checked providers are offered jobs.
class VerificationScreen extends ConsumerStatefulWidget {
  const VerificationScreen({super.key});

  @override
  ConsumerState<VerificationScreen> createState() => _VerificationScreenState();
}

class _VerificationScreenState extends ConsumerState<VerificationScreen> {
  var _busy = false;
  final _name = TextEditingController();
  final _number = TextEditingController();
  final _dob = TextEditingController();
  final _district = TextEditingController();
  var _filled = false;

  @override
  void dispose() {
    for (final c in [_name, _number, _dob, _district]) {
      c.dispose();
    }
    super.dispose();
  }

  /// Fills the form once from the last check, so a rejected provider only
  /// fixes what was wrong.
  void _prefill(MyProviderState s) {
    if (_filled) return;
    _filled = true;
    _name.text = s.card.fullName.isEmpty ? s.name : s.card.fullName;
    _number.text = s.card.number;
    _dob.text = s.card.dateOfBirth;
    _district.text = s.card.district;
  }

  CardDetails get _card => CardDetails(
    fullName: _name.text.trim(),
    number: _number.text.trim(),
    dateOfBirth: _dob.text.trim(),
    district: _district.text.trim(),
  );

  bool get _detailsFilled =>
      [_name, _number, _dob, _district].every((c) => c.text.trim().isNotEmpty);

  void _refresh() {
    ref.invalidate(myProviderStateProvider);
    ref.invalidate(myDocumentsProvider);
  }

  Future<void> _run(Future<void> Function() action, [String? done]) async {
    setState(() => _busy = true);
    try {
      await action();
      _refresh();
      if (done != null && mounted) context.showMessage(done);
    } catch (error) {
      if (mounted) context.showError(error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _addCard(String kind) async {
    final bytes = await pickOnePhoto(context);
    if (bytes == null) return;
    await _run(() => ref.read(providerApiProvider).addDocument(kind, bytes));
  }

  Future<void> _addCertificate() async {
    final bytes = await pickOnePhoto(context);
    if (bytes == null || !mounted) return;
    final label = await context.askForText(
      title: tr('Name this certificate'),
      message: tr('For example: CTEVT plumbing level 1.'),
      label: tr('Certificate name'),
      action: tr('Add'),
    );
    if (label == null) return;
    await _run(
      () => ref
          .read(providerApiProvider)
          .addDocument(DocumentKind.certificate, bytes, label: label),
    );
  }

  Future<void> _delete(ProviderDocument doc) async {
    final yes = await context.confirm(
      title: tr('Remove this document?'),
      message: doc.kind == DocumentKind.certificate
          ? tr('It will no longer be shown to our team.')
          : doc.kind == DocumentKind.police
          ? tr('The Police checked badge is removed with it.')
          : tr(
              'If you were verified, the badge is removed until a new check passes.',
            ),
      action: tr('Remove'),
      destructive: true,
    );
    if (!yes) return;
    await _run(() => ref.read(providerApiProvider).deleteDocument(doc.id));
  }

  Future<void> _addPolice() async {
    final bytes = await pickOnePhoto(context);
    if (bytes == null) return;
    await _run(
      () =>
          ref.read(providerApiProvider).addDocument(DocumentKind.police, bytes),
    );
  }

  Future<void> _submit() async {
    await _run(
      () => ref.read(providerApiProvider).submitCheck(_card),
      tr('Sent. We usually check documents within one working day.'),
    );
    // The profile shows the badge state, so refresh the signed-in user too.
    ref.invalidate(authControllerProvider);
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(myProviderStateProvider);
    final docs = ref.watch(myDocumentsProvider);
    return ToolPage(
      title: tr('Identity check'),
      onRefresh: () async => _refresh(),
      children: [
        ToolAsync(
          value: state,
          onRetry: _refresh,
          builder: (s) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (s.selfie.showing) ...[
                SelfieCard(state: s),
                const SizedBox(height: AppTheme.gapMd),
              ],
              // A paused badge is explained by the selfie card above.
              if (!s.selfie.paused) _StatusBanner(state: s),
            ],
          ),
        ),
        const SizedBox(height: AppTheme.gapLg),
        ToolAsync(
          value: docs,
          onRetry: _refresh,
          builder: (rows) {
            final s = state.value;
            if (s != null) _prefill(s);
            final status = s?.checkStatus ?? '';
            final locked = status == CheckStatus.pending;
            final frozen = locked || status == CheckStatus.approved;
            ProviderDocument? find(String kind) =>
                rows.where((d) => d.kind == kind).firstOrNull;
            final front = find(DocumentKind.front);
            final back = find(DocumentKind.back);
            final selfie = find(DocumentKind.selfie);
            final police = find(DocumentKind.police);
            final certificates = rows
                .where((d) => d.kind == DocumentKind.certificate)
                .toList();
            final canSubmit =
                !frozen &&
                front != null &&
                back != null &&
                selfie != null &&
                _detailsFilled;
            final muted = context.text.bodySmall!.copyWith(
              color: context.palette.muted,
            );
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SectionTitle(tr('1. Your citizenship card')),
                Text(
                  tr(
                    'Take clear photos of both sides, with all four corners '
                    'showing and nothing covered.',
                  ),
                  style: context.text.bodySmall!.copyWith(
                    color: context.palette.muted,
                  ),
                ),
                const SizedBox(height: AppTheme.gapMd),
                Row(
                  children: [
                    Expanded(
                      child: _CardSlot(
                        label: tr('Front'),
                        doc: front,
                        onAdd: locked || _busy
                            ? null
                            : () => _addCard(DocumentKind.front),
                      ),
                    ),
                    const SizedBox(width: AppTheme.gapMd),
                    Expanded(
                      child: _CardSlot(
                        label: tr('Back'),
                        doc: back,
                        onAdd: locked || _busy
                            ? null
                            : () => _addCard(DocumentKind.back),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppTheme.gapXl),
                SectionTitle(tr('2. A selfie holding your card')),
                Text(
                  tr(
                    'Hold the front of the card next to your face. Both must '
                    'be clear, in good light, with nothing covering your face.',
                  ),
                  style: muted,
                ),
                const SizedBox(height: AppTheme.gapMd),
                Center(
                  child: SizedBox(
                    width: 220,
                    child: _CardSlot(
                      label: tr('Selfie'),
                      doc: selfie,
                      aspectRatio: 1,
                      icon: Icons.face_retouching_natural_rounded,
                      onAdd: locked || _busy
                          ? null
                          : () => _addCard(DocumentKind.selfie),
                    ),
                  ),
                ),
                const SizedBox(height: AppTheme.gapXl),
                SectionTitle(tr('3. Details on your card')),
                Text(
                  tr(
                    'Type them exactly as printed, so our team can check them '
                    'against the photos.',
                  ),
                  style: muted,
                ),
                const SizedBox(height: AppTheme.gapMd),
                TextField(
                  controller: _name,
                  enabled: !frozen,
                  textCapitalization: TextCapitalization.words,
                  decoration: InputDecoration(labelText: tr('Full name')),
                  onChanged: (_) => setState(() {}),
                ),
                const SizedBox(height: AppTheme.gapMd),
                TextField(
                  controller: _number,
                  enabled: !frozen,
                  decoration: InputDecoration(
                    labelText: tr('Citizenship number'),
                    hintText: '27-01-75-12345',
                  ),
                  onChanged: (_) => setState(() {}),
                ),
                const SizedBox(height: AppTheme.gapMd),
                TextField(
                  controller: _dob,
                  enabled: !frozen,
                  keyboardType: TextInputType.datetime,
                  decoration: InputDecoration(
                    labelText: tr('Date of birth (B.S.)'),
                    hintText: '2050-04-15',
                    helperText: tr('Year-month-day in Bikram Sambat'),
                  ),
                  onChanged: (_) => setState(() {}),
                ),
                const SizedBox(height: AppTheme.gapMd),
                TextField(
                  controller: _district,
                  enabled: !frozen,
                  textCapitalization: TextCapitalization.words,
                  decoration: InputDecoration(
                    labelText: tr('District that issued the card'),
                  ),
                  onChanged: (_) => setState(() {}),
                ),
                const SizedBox(height: AppTheme.gapXl),
                SectionTitle(tr('Police clearance report (optional)')),
                Text(
                  tr(
                    'A police report from Nepal Police less than a year old '
                    'earns a Police checked badge on your profile and bids.',
                  ),
                  style: muted,
                ),
                const SizedBox(height: AppTheme.gapSm),
                if (s != null && (police != null || s.police.status.isNotEmpty))
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppTheme.gapSm),
                    child: _PoliceBanner(police: s.police),
                  ),
                if (police != null)
                  _DocRow(
                    doc: police,
                    title: tr('Police clearance report'),
                    onDelete: _busy ? null : () => _delete(police),
                  ),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: _busy ? null : _addPolice,
                    icon: Icon(
                      police == null
                          ? Icons.add_rounded
                          : Icons.upload_file_rounded,
                    ),
                    label: Text(
                      police == null
                          ? tr('Add the report')
                          : tr('Upload a new report'),
                    ),
                  ),
                ),
                const SizedBox(height: AppTheme.gapXl),
                SectionTitle(
                  tr('Skill certificates (optional)'),
                  trailing: '${certificates.length}/5',
                ),
                for (final c in certificates)
                  _DocRow(
                    doc: c,
                    title: c.label.isEmpty ? tr('Certificate') : c.label,
                    onDelete: locked || _busy ? null : () => _delete(c),
                  ),
                if (certificates.length < 5 && !locked)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      onPressed: _busy ? null : _addCertificate,
                      icon: const Icon(Icons.add_rounded),
                      label: Text(tr('Add a certificate')),
                    ),
                  ),
                const SizedBox(height: AppTheme.gapXl),
                InfoBanner(
                  icon: Icons.lock_outline_rounded,
                  title: tr('Who sees these'),
                  message: tr(
                    'Only Subidha360 staff, to check who you are. Customers '
                    'only see your badges, never your documents.',
                  ),
                ),
                const SizedBox(height: AppTheme.gapXl),
                if (!frozen && !canSubmit)
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppTheme.gapSm),
                    child: Text(
                      tr(
                        'Add both sides of the card, the selfie and all four '
                        'details to send.',
                      ),
                      textAlign: TextAlign.center,
                      style: muted,
                    ),
                  ),
                if (status != CheckStatus.approved)
                  FilledButton(
                    onPressed: canSubmit && !_busy ? _submit : null,
                    child: Text(
                      locked
                          ? tr('Waiting for our check')
                          : tr('Send for checking'),
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _StatusBanner extends StatelessWidget {
  const _StatusBanner({required this.state});

  final MyProviderState state;

  @override
  Widget build(BuildContext context) {
    return switch (state.checkStatus) {
      CheckStatus.pending => InfoBanner(
        tone: Tone.warning,
        icon: Icons.hourglass_top_rounded,
        title: tr('Being checked'),
        message: tr(
          'We usually check documents within one working day. You start '
          'getting jobs as soon as you are approved.',
        ),
      ),
      CheckStatus.approved => InfoBanner(
        tone: Tone.success,
        icon: Icons.verified_rounded,
        title: tr('You are verified'),
        message: tr(
          'You are offered jobs near you, customers see a Verified badge on '
          'your bids, and you can withdraw your earnings.',
        ),
      ),
      CheckStatus.rejected => InfoBanner(
        tone: Tone.danger,
        icon: Icons.error_outline_rounded,
        title: tr('Not passed yet'),
        message: '${tr(state.checkReason)} ${tr('Fix this, then send again.')}',
      ),
      _ when state.verified => InfoBanner(
        tone: Tone.success,
        icon: Icons.verified_rounded,
        title: tr('You are verified'),
        message: tr('Our team checked your identity in person.'),
      ),
      _ => InfoBanner(
        tone: Tone.warning,
        icon: Icons.badge_outlined,
        title: tr('Verify your identity to start getting jobs'),
        message: tr(
          'Customers let providers into their homes, so we check everyone '
          'before they are offered jobs. It takes a few minutes.',
        ),
      ),
    };
  }
}

/// An uploaded optional document, such as a certificate.
class _DocRow extends ConsumerWidget {
  const _DocRow({
    required this.doc,
    required this.title,
    required this.onDelete,
  });

  final ProviderDocument doc;
  final String title;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppTheme.gapSm),
      child: AppCard(
        padding: const EdgeInsets.all(AppTheme.gapMd),
        child: Row(
          children: [
            SizedBox.square(
              dimension: 52,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(AppTheme.radiusSm),
                child: doc.isImage
                    ? BytesImage(
                        bytes: ref.watch(documentBytesProvider(doc.id)),
                      )
                    : const IconTile(icon: Icons.picture_as_pdf_outlined),
              ),
            ),
            const SizedBox(width: AppTheme.gapMd),
            Expanded(child: Text(title, style: context.text.titleSmall)),
            if (onDelete != null)
              IconButton(
                tooltip: tr('Remove'),
                onPressed: onDelete,
                icon: const Icon(Icons.delete_outline_rounded),
              ),
          ],
        ),
      ),
    );
  }
}

class _CardSlot extends ConsumerWidget {
  const _CardSlot({
    required this.label,
    required this.doc,
    required this.onAdd,
    this.aspectRatio = 1.58,
    this.icon = Icons.add_a_photo_outlined,
  });

  final String label;
  final ProviderDocument? doc;
  final VoidCallback? onAdd;
  final double aspectRatio;
  final IconData icon;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final d = doc;
    return Semantics(
      button: onAdd != null,
      label: d == null ? tr('Add the {0} photo', [label]) : label,
      child: Material(
        color: context.colors.primaryContainer,
        borderRadius: BorderRadius.circular(AppTheme.radiusMd),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onAdd,
          child: AspectRatio(
            aspectRatio: aspectRatio,
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (d != null)
                  BytesImage(bytes: ref.watch(documentBytesProvider(d.id)))
                else
                  Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(icon, color: context.colors.onPrimaryContainer),
                      const SizedBox(height: AppTheme.gapXs),
                      Text(
                        label,
                        style: context.text.labelMedium!.copyWith(
                          color: context.colors.onPrimaryContainer,
                        ),
                      ),
                    ],
                  ),
                if (d != null)
                  Positioned(
                    left: 6,
                    bottom: 6,
                    child: Pill(
                      label: '$label · ${d.createdAt.shortDate}',
                      tone: Tone.neutral,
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

/// Where the police report stands, and when the badge runs out.
class _PoliceBanner extends StatelessWidget {
  const _PoliceBanner({required this.police});

  final PoliceStatus police;

  @override
  Widget build(BuildContext context) {
    final until = police.validUntil?.shortDate ?? '';
    final (tone, icon, title, message) = switch (police.status) {
      'PENDING' => (
        Tone.info,
        Icons.hourglass_top_rounded,
        tr('Being checked'),
        police.valid
            ? tr('Your current badge stays on until {0}.', [until])
            : tr('We usually check reports within one working day.'),
      ),
      'REJECTED' => (
        Tone.danger,
        Icons.error_outline_rounded,
        tr('Report not accepted'),
        police.valid
            ? '${tr(police.reason)} ${tr('Your current badge stays on until {0}.', [until])}'
            : '${tr(police.reason)} ${tr('Upload a new report.')}',
      ),
      _ when police.endingSoon => (
        Tone.warning,
        Icons.schedule_rounded,
        tr('Renew your police report'),
        tr(
          'Your badge runs out on {0}. Get a new report from Nepal Police and upload it here.',
          [until],
        ),
      ),
      _ when police.valid => (
        Tone.success,
        Icons.local_police_rounded,
        tr('Police checked'),
        tr('Customers see the badge until {0}.', [until]),
      ),
      _ => (
        Tone.warning,
        Icons.history_rounded,
        tr('Report out of date'),
        tr(
          'Your police report is more than a year old. Upload a new one to get the badge back.',
        ),
      ),
    };
    return InfoBanner(tone: tone, icon: icon, title: title, message: message);
  }
}
