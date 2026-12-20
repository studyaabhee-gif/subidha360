import 'package:flutter/material.dart';

import '../../../core/extensions/context_extensions.dart';
import '../../../core/l10n/tr.dart';
import '../../../core/theme/app_theme.dart';
import '../domain/customer_rating.dart';

/// Lets a provider privately rate the customer after a job. Returns the
/// rating, or null if the sheet is closed.
class CustomerRatingSheet extends StatefulWidget {
  const CustomerRatingSheet({super.key});

  @override
  State<CustomerRatingSheet> createState() => _CustomerRatingSheetState();
}

class _CustomerRatingSheetState extends State<CustomerRatingSheet> {
  final _note = TextEditingController();
  final _problems = <String>{};
  var _rating = 0;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final muted = context.text.bodyMedium!.copyWith(
      color: context.palette.muted,
    );
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        child: SingleChildScrollView(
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
              Text(
                tr('How was this customer?'),
                style: context.text.headlineSmall,
              ),
              const SizedBox(height: AppTheme.gapXs),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.lock_outline_rounded,
                    size: 16,
                    color: context.palette.muted,
                  ),
                  const SizedBox(width: AppTheme.gapXs),
                  Expanded(
                    child: Text(
                      tr(
                        'Private. The customer never sees this. It helps our team keep providers safe.',
                      ),
                      style: muted,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppTheme.gapLg),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var i = 1; i <= 5; i++)
                    IconButton(
                      tooltip: tr('{0} out of 5', [i]),
                      iconSize: 38,
                      onPressed: () => setState(() => _rating = i),
                      icon: Icon(
                        i <= _rating
                            ? Icons.star_rounded
                            : Icons.star_outline_rounded,
                        color: context.colors.secondary,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: AppTheme.gapMd),
              Text(tr('Anything go wrong?'), style: context.text.titleSmall),
              const SizedBox(height: AppTheme.gapSm),
              Wrap(
                spacing: AppTheme.gapSm,
                runSpacing: AppTheme.gapSm,
                children: [
                  for (final MapEntry(key: code, value: label)
                      in customerProblems.entries)
                    FilterChip(
                      label: Text(tr(label)),
                      selected: _problems.contains(code),
                      selectedColor: context.colors.errorContainer,
                      backgroundColor: context.colors.surface,
                      side: BorderSide(color: context.palette.line),
                      onSelected: (on) => setState(
                        () => on ? _problems.add(code) : _problems.remove(code),
                      ),
                    ),
                ],
              ),
              if (_problems.contains('unsafe')) ...[
                const SizedBox(height: AppTheme.gapSm),
                Text(
                  tr(
                    'Our team will look into this. If you are in danger now, call the police on 100.',
                  ),
                  style: context.text.bodySmall!.copyWith(
                    color: context.colors.error,
                  ),
                ),
              ],
              const SizedBox(height: AppTheme.gapLg),
              TextField(
                controller: _note,
                minLines: 2,
                maxLines: 4,
                maxLength: 300,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(
                  hintText: tr('Anything our team should know? (optional)'),
                ),
              ),
              const SizedBox(height: AppTheme.gapSm),
              FilledButton(
                onPressed: _rating == 0
                    ? null
                    : () => Navigator.pop(
                        context,
                        CustomerRating(
                          rating: _rating,
                          tags: [
                            for (final code in customerProblems.keys)
                              if (_problems.contains(code)) code,
                          ],
                          note: _note.text.trim(),
                        ),
                      ),
                child: Text(tr('Save rating')),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
