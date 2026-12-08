import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/l10n/tr.dart';
import '../../../core/widgets/illustrations.dart';
import '../../../core/widgets/ui.dart';

/// Shown for a link that leads nowhere: a lost traveller and a way home.
class NotFoundPage extends StatelessWidget {
  const NotFoundPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: EmptyState(
                icon: Icons.explore_off_rounded,
                scene: Scene.lost,
                title: tr('This page has wandered off'),
                message: tr(
                  'The link may be old or mistyped. Everything else is where '
                  'you left it.',
                ),
                action: FilledButton.icon(
                  onPressed: () => context.go('/'),
                  icon: const Icon(Icons.home_rounded),
                  label: Text(tr('Go home')),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
