import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/widgets/glass_sheet.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../core/l10n/tr.dart';
import '../../../core/motion/motion.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/ui.dart';
import '../../auth/data/auth_repository.dart';
import '../../auth/domain/user.dart';
import '../../auth/providers/auth_controller.dart';
import '../data/job_repository.dart';
import '../domain/job.dart';

/// Nepal Police emergency number.
const policeNumber = '100';

// ---------------------------------------------------------------------------
// Start code
// ---------------------------------------------------------------------------

/// The customer's start code for a hired job.
final startCodeProvider = FutureProvider.autoDispose.family<String, String>(
  (ref, jobId) => ref.watch(jobRepositoryProvider).startCode(jobId),
);

/// Shown to the customer once someone is hired: the code the provider must
/// enter to start work, so the person at the door is the verified one.
class StartCodeCard extends ConsumerStatefulWidget {
  const StartCodeCard({required this.jobId, super.key});

  final String jobId;

  @override
  ConsumerState<StartCodeCard> createState() => _StartCodeCardState();
}

class _StartCodeCardState extends ConsumerState<StartCodeCard> {
  var _busy = false;

  Future<void> _renew() async {
    final sure = await context.confirm(
      title: tr('Make a new start code?'),
      message: tr(
        'Use this if you shared the code with the wrong person, or the '
        'provider was locked out after wrong tries. The old code stops '
        'working.',
      ),
      action: tr('New code'),
    );
    if (!sure) return;
    setState(() => _busy = true);
    try {
      await ref
          .read(jobRepositoryProvider)
          .startCode(widget.jobId, fresh: true);
      ref.invalidate(startCodeProvider(widget.jobId));
      if (mounted) context.showMessage(tr('New start code made.'));
    } catch (error) {
      if (mounted) context.showError(error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tone = context.palette.tone(Tone.brand);
    final code = ref.watch(startCodeProvider(widget.jobId));
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const IconTile(icon: Icons.pin_outlined, size: 40),
              const SizedBox(width: AppTheme.gapMd),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(tr('Start code'), style: context.text.titleSmall),
                    Text(
                      tr('Give it to your provider when they arrive'),
                      style: context.text.bodySmall!.copyWith(
                        color: context.palette.muted,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppTheme.gapMd),
          switch (code) {
            AsyncData(:final value) => Semantics(
              label: tr('Start code {0}', [value.split('').join(' ')]),
              excludeSemantics: true,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (final digit in value.split(''))
                    Container(
                      width: 52,
                      height: 60,
                      margin: const EdgeInsets.symmetric(horizontal: 5),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: tone.background,
                        borderRadius: BorderRadius.circular(AppTheme.radiusMd),
                      ),
                      child: Text(
                        digit,
                        style: context.text.headlineMedium!.copyWith(
                          color: tone.foreground,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                ],
              ),
            ),
            AsyncError() => Text(
              tr("The start code couldn't load. Pull down to try again."),
              style: context.text.bodySmall!.copyWith(
                color: context.colors.error,
              ),
            ),
            _ => const Center(
              child: SizedBox.square(
                dimension: 28,
                child: CircularProgressIndicator(strokeWidth: 2.5),
              ),
            ),
          },
          const SizedBox(height: AppTheme.gapMd),
          Text(
            tr(
              'Work can only start with this code. Do not share it by phone '
              'before the provider is at your door.',
            ),
            style: context.text.bodySmall!.copyWith(
              color: context.palette.muted,
            ),
          ),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: _busy ? null : _renew,
              child: Text(tr('New code')),
            ),
          ),
        ],
      ),
    );
  }
}

/// Asks the provider for the customer's 4-digit start code.
Future<String?> askStartCode(BuildContext context) => showGlassSheet<String>(
  context: context,
  isScrollControlled: true,
  builder: (_) => const _StartCodeSheet(),
);

class _StartCodeSheet extends StatefulWidget {
  const _StartCodeSheet();

  @override
  State<_StartCodeSheet> createState() => _StartCodeSheetState();
}

class _StartCodeSheetState extends State<_StartCodeSheet> {
  final _code = TextEditingController();

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ready = _code.text.length == 4;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppTheme.gapXl,
        0,
        AppTheme.gapXl,
        MediaQuery.viewInsetsOf(context).bottom + AppTheme.gapXl,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(tr('Enter the start code'), style: context.text.titleLarge),
          const SizedBox(height: AppTheme.gapXs),
          Text(
            tr(
              'Ask the customer for the 4-digit code in their app. It shows '
              'that you are the provider they hired.',
            ),
            style: context.text.bodyMedium!.copyWith(
              color: context.palette.muted,
            ),
          ),
          const SizedBox(height: AppTheme.gapLg),
          TextField(
            controller: _code,
            autofocus: true,
            keyboardType: TextInputType.number,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(4),
            ],
            textAlign: TextAlign.center,
            style: context.text.headlineMedium!.copyWith(letterSpacing: 14),
            decoration: InputDecoration(
              hintText: '••••',
              labelText: tr('Start code'),
            ),
            onChanged: (_) => setState(() {}),
            onSubmitted: (_) {
              if (ready) Navigator.pop(context, _code.text);
            },
          ),
          const SizedBox(height: AppTheme.gapLg),
          FilledButton(
            onPressed: ready ? () => Navigator.pop(context, _code.text) : null,
            child: Text(tr('Start work')),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// SOS
// ---------------------------------------------------------------------------

/// Whether a job is one where SOS applies: booked or under way.
bool sosAvailable(Job job, String userId) =>
    (job.isSeeker(userId) || job.isAssignedProvider(userId)) &&
    (job.status == JobStatus.accepted ||
        job.status == JobStatus.inProgress ||
        job.status == JobStatus.disputed);

/// A red SOS button for the job page's top bar.
class SosButton extends ConsumerWidget {
  const SosButton({required this.job, super.key});

  final Job job;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final red = context.colors.error;
    return Padding(
      padding: const EdgeInsets.only(right: AppTheme.gapXs),
      child: TextButton(
        style: TextButton.styleFrom(
          foregroundColor: red,
          backgroundColor: red.withValues(alpha: 0.08),
          minimumSize: const Size(0, 36),
          padding: const EdgeInsets.symmetric(horizontal: 14),
          shape: const StadiumBorder(),
        ),
        onPressed: () => showSos(context, ref, job),
        child: Text(
          tr('SOS'),
          semanticsLabel: tr('Get help now'),
          style: const TextStyle(fontWeight: FontWeight.w800, letterSpacing: 1),
        ),
      ),
    );
  }
}

/// Opens the help sheet: alert the team and emergency contact, or call the
/// police.
Future<void> showSos(BuildContext context, WidgetRef ref, Job job) async {
  final contact = ref.read(authControllerProvider).value?.emergencyContact;
  final choice = await showGlassSheet<String>(
    context: context,
    builder: (sheet) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppTheme.gapXl,
          0,
          AppTheme.gapXl,
          AppTheme.gapLg,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                IconTile(icon: Icons.sos_rounded, tone: Tone.danger, size: 44),
                const SizedBox(width: AppTheme.gapMd),
                Expanded(
                  child: Text(
                    tr('Do you need help?'),
                    style: sheet.text.titleLarge,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppTheme.gapMd),
            Text(
              contact == null
                  ? tr(
                      'We alert the Subidha360 team at once with this job and '
                      'your location. Add an emergency contact in your profile '
                      'and we text them too.',
                    )
                  : tr(
                      'We alert the Subidha360 team at once, and text {0} '
                      'this job, who is with you and your location.',
                      [contact.name],
                    ),
              style: sheet.text.bodyMedium!.copyWith(
                color: sheet.palette.muted,
              ),
            ),
            const SizedBox(height: AppTheme.gapLg),
            _HoldToSend(
              label: tr('Send SOS alert'),
              onSend: () => Navigator.pop(sheet, 'alert'),
            ),
            const SizedBox(height: AppTheme.gapSm),
            OutlinedButton.icon(
              onPressed: () => Navigator.pop(sheet, 'police'),
              icon: const Icon(Icons.local_police_outlined),
              label: Text(tr('Call police ({0})', [policeNumber])),
            ),
          ],
        ),
      ),
    ),
  );
  if (!context.mounted) return;
  switch (choice) {
    case 'police':
      await launchUrl(Uri(scheme: 'tel', path: policeNumber));
    case 'alert':
      await _sendSos(context, ref, job);
  }
}

Future<void> _sendSos(BuildContext context, WidgetRef ref, Job job) async {
  // Send at once with the job's address if the phone is slow to find itself.
  double? lat, lng;
  try {
    final permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.always ||
        permission == LocationPermission.whileInUse) {
      final p = await Geolocator.getCurrentPosition().timeout(
        const Duration(seconds: 4),
      );
      lat = p.latitude;
      lng = p.longitude;
    }
  } catch (_) {}
  try {
    final res = await ref
        .read(jobRepositoryProvider)
        .sos(job.id, lat: lat, lng: lng);
    if (!context.mounted) return;
    await showDialog<void>(
      context: context,
      builder: (dialog) => AlertDialog(
        icon: Icon(
          Icons.check_circle_rounded,
          color: dialog.palette.tone(Tone.success).foreground,
          size: 40,
        ),
        title: Text(tr('Help is on the way')),
        content: Text(
          [
            res.alreadyReceived
                ? tr('Our team already has your alert and is acting on it.')
                : tr('Our team has your alert and will call you now.'),
            if (res.contactAlerted)
              tr('{0} has been sent a text with your location.', [
                res.contactName,
              ]),
            tr('If you are in danger, call the police on {0}.', [policeNumber]),
          ].join('\n\n'),
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(dialog);
              launchUrl(Uri(scheme: 'tel', path: policeNumber));
            },
            child: Text(tr('Call police ({0})', [policeNumber])),
          ),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(0, 44)),
            onPressed: () => Navigator.pop(dialog),
            child: Text(tr('OK')),
          ),
        ],
      ),
    );
  } catch (error) {
    if (context.mounted) context.showError(error);
  }
}

// ---------------------------------------------------------------------------
// Emergency contact
// ---------------------------------------------------------------------------

/// Lets a person set or remove who is texted when they press SOS.
Future<void> showEmergencyContactSheet(BuildContext context) =>
    showGlassSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => const _EmergencyContactSheet(),
    );

class _EmergencyContactSheet extends ConsumerStatefulWidget {
  const _EmergencyContactSheet();

  @override
  ConsumerState<_EmergencyContactSheet> createState() =>
      _EmergencyContactSheetState();
}

class _EmergencyContactSheetState
    extends ConsumerState<_EmergencyContactSheet> {
  late final EmergencyContact? _current = ref
      .read(authControllerProvider)
      .value
      ?.emergencyContact;
  late final _name = TextEditingController(text: _current?.name ?? '');
  late final _phone = TextEditingController(
    text: (_current?.phone ?? '').replaceFirst('+977', ''),
  );
  var _busy = false;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  void _setContact(EmergencyContact? c) {
    final user = ref.read(authControllerProvider).value;
    if (user == null) return;
    ref
        .read(authControllerProvider.notifier)
        .setUser(user.copyWith(emergencyContact: c));
  }

  Future<void> _save() async {
    setState(() => _busy = true);
    try {
      final c = await ref
          .read(authRepositoryProvider)
          .setEmergencyContact(_name.text.trim(), _phone.text.trim());
      _setContact(c);
      if (mounted) {
        Navigator.pop(context);
        context.showMessage(tr('Emergency contact saved.'));
      }
    } catch (error) {
      if (mounted) context.showError(error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _remove() async {
    setState(() => _busy = true);
    try {
      await ref.read(authRepositoryProvider).removeEmergencyContact();
      _setContact(null);
      if (mounted) Navigator.pop(context);
    } catch (error) {
      if (mounted) context.showError(error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppTheme.gapXl,
        0,
        AppTheme.gapXl,
        MediaQuery.viewInsetsOf(context).bottom + AppTheme.gapXl,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(tr('Emergency contact'), style: context.text.titleLarge),
          const SizedBox(height: AppTheme.gapXs),
          Text(
            tr(
              'If you press SOS during a job, we text this person the job, '
              'who is with you and your location. We never contact them '
              'otherwise.',
            ),
            style: context.text.bodyMedium!.copyWith(
              color: context.palette.muted,
            ),
          ),
          const SizedBox(height: AppTheme.gapLg),
          TextField(
            controller: _name,
            textCapitalization: TextCapitalization.words,
            decoration: InputDecoration(labelText: tr('Name')),
          ),
          const SizedBox(height: AppTheme.gapMd),
          TextField(
            controller: _phone,
            keyboardType: TextInputType.phone,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(10),
            ],
            decoration: InputDecoration(
              labelText: tr('Mobile number'),
              prefixText: '+977  ',
              hintText: '98XXXXXXXX',
            ),
          ),
          const SizedBox(height: AppTheme.gapLg),
          FilledButton(
            onPressed: _busy ? null : _save,
            child: Text(tr('Save')),
          ),
          if (_current != null) ...[
            const SizedBox(height: AppTheme.gapSm),
            TextButton(
              onPressed: _busy ? null : _remove,
              style: TextButton.styleFrom(
                foregroundColor: context.colors.error,
              ),
              child: Text(tr('Remove contact')),
            ),
          ],
        ],
      ),
    );
  }
}

/// The SOS send button: hold it while a ring fills, so a pocket or a slip
/// can't send an alert. Screen readers send with a normal double tap, and so
/// does anyone whose device asks for less motion.
class _HoldToSend extends StatefulWidget {
  const _HoldToSend({required this.label, required this.onSend});

  final String label;
  final VoidCallback onSend;

  @override
  State<_HoldToSend> createState() => _HoldToSendState();
}

class _HoldToSendState extends State<_HoldToSend>
    with SingleTickerProviderStateMixin {
  late final _hold =
      AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 1200),
      )..addStatusListener((status) {
        if (status == AnimationStatus.completed) {
          HapticFeedback.heavyImpact();
          widget.onSend();
        }
      });

  @override
  void dispose() {
    _hold.dispose();
    super.dispose();
  }

  void _down() {
    if (Motion.reduced(context)) return;
    HapticFeedback.selectionClick();
    _hold.forward();
  }

  void _up() {
    if (_hold.isCompleted) return;
    _hold.animateBack(0, duration: const Duration(milliseconds: 250));
  }

  @override
  Widget build(BuildContext context) {
    final red = context.colors.error;
    final instant = Motion.reduced(context);
    return Semantics(
      button: true,
      label: widget.label,
      onTap: widget.onSend,
      excludeSemantics: true,
      child: GestureDetector(
        onTapDown: (_) => _down(),
        onTapUp: (_) => instant ? widget.onSend() : _up(),
        onTapCancel: _up,
        child: AnimatedBuilder(
          animation: _hold,
          builder: (context, _) {
            final t = _hold.value;
            return Container(
              height: 56,
              decoration: BoxDecoration(
                color: Color.lerp(red, Colors.black, 0.15 * t),
                borderRadius: BorderRadius.circular(AppTheme.radiusMd),
                // A red glow swells around the button while it is held.
                boxShadow: [
                  if (t > 0)
                    BoxShadow(
                      color: red.withValues(alpha: 0.55 * t),
                      blurRadius: 28 * t,
                      spreadRadius: 6 * t,
                    ),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(AppTheme.radiusMd),
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    // The fill sweeps across as the hold goes on.
                    Positioned.fill(
                      child: FractionallySizedBox(
                        alignment: Alignment.centerLeft,
                        widthFactor: t,
                        child: ColoredBox(
                          color: Colors.white.withValues(alpha: 0.18),
                        ),
                      ),
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SizedBox.square(
                          dimension: 26,
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              CircularProgressIndicator(
                                value: t,
                                strokeWidth: 3,
                                color: Colors.white,
                                backgroundColor: Colors.white24,
                              ),
                              const Icon(
                                Icons.sos_rounded,
                                size: 14,
                                color: Colors.white,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: AppTheme.gapSm + 2),
                        Text(
                          instant
                              ? widget.label
                              : t > 0
                              ? tr('Keep holding…')
                              : tr('Hold to send SOS'),
                          style: context.text.titleSmall!.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
