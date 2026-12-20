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

/// Asks a verified provider for the occasional fresh selfie, or says where
/// the last one stands. Shows nothing when no check is under way.
class SelfieCard extends ConsumerStatefulWidget {
  const SelfieCard({required this.state, super.key});

  final MyProviderState state;

  @override
  ConsumerState<SelfieCard> createState() => _SelfieCardState();
}

class _SelfieCardState extends ConsumerState<SelfieCard> {
  var _busy = false;

  Future<void> _take() async {
    final bytes = await takeSelfie(context);
    if (bytes == null || !mounted) return;
    setState(() => _busy = true);
    try {
      await ref.read(providerApiProvider).sendSelfie(bytes);
      ref.invalidate(myProviderStateProvider);
      ref.invalidate(authControllerProvider);
      if (mounted) {
        context.showMessage(
          tr('Sent. We usually check it within one working day.'),
        );
      }
    } catch (error) {
      if (mounted) context.showError(error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.state.selfie;
    if (!s.showing) return const SizedBox.shrink();
    final due = s.dueBy;
    final (tone, title, message) = switch (s.status) {
      SelfieState.pending => (
        Tone.info,
        tr('Selfie sent'),
        s.paused
            ? tr(
                'Our team is checking it, usually within one working day. You get jobs again as soon as it passes.',
              )
            : tr('Our team is checking it, usually within one working day.'),
      ),
      SelfieState.rejected => (
        Tone.danger,
        tr('Selfie not accepted'),
        '${tr(s.reason)} ${tr('Your Verified badge is paused until a new selfie passes.')}',
      ),
      _ when s.paused => (
        Tone.danger,
        tr('Verified badge paused'),
        tr(
          'Send the selfie we asked for to start getting jobs again. It takes a minute.',
        ),
      ),
      _ => (
        Tone.warning,
        tr('Time for a quick selfie'),
        due == null
            ? tr(
                'To keep your Verified badge, take a selfie. It shows nobody else is using your account.',
              )
            : tr(
                'To keep your Verified badge, take a selfie by {0}. It shows nobody else is using your account.',
                [due.shortDate],
              ),
      ),
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        InfoBanner(
          tone: tone,
          icon: Icons.face_retouching_natural_rounded,
          title: title,
          message: message,
        ),
        if (s.needed) ...[
          const SizedBox(height: AppTheme.gapSm),
          FilledButton.icon(
            onPressed: _busy ? null : _take,
            icon: const Icon(Icons.photo_camera_front_outlined),
            label: Text(
              s.status == SelfieState.rejected
                  ? tr('Take a new selfie')
                  : tr('Take the selfie'),
            ),
          ),
          const SizedBox(height: AppTheme.gapXs),
          Text(
            tr(
              'Face the camera in good light, with nothing covering your face. You do not need your card.',
            ),
            style: context.text.bodySmall!.copyWith(
              color: context.palette.muted,
            ),
          ),
        ],
      ],
    );
  }
}
