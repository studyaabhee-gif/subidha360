import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/tr.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../core/extensions/money_extensions.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/ui.dart';
import '../../provider/data/provider_api.dart';
import '../../provider/domain/provider_models.dart';
import '../domain/bid.dart';

/// The platform's share, shown so providers can price with their eyes open. The
/// server applies its own COMMISSION_BPS, so keep the two in step.
const commissionPercent = 10;

int providerTakeHome(int paisa) => paisa - paisa * commissionPercent ~/ 100;

/// Returns a [BidDraft], or null if dismissed. Saved quotes for the job's
/// [categoryId] fill the form in one tap.
class BidSheet extends ConsumerStatefulWidget {
  const BidSheet({this.categoryId = 0, super.key});

  final int categoryId;

  @override
  ConsumerState<BidSheet> createState() => _BidSheetState();
}

class _BidSheetState extends ConsumerState<BidSheet> {
  final _amount = TextEditingController();
  final _note = TextEditingController();
  final _title = TextEditingController();
  var _partsIncluded = false;
  var _save = false;
  var _saving = false;
  String? _picked;

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    _title.dispose();
    super.dispose();
  }

  void _use(QuoteTemplate t) => setState(() {
    _picked = t.id;
    _amount.text = (t.amountPaisa / 100).toStringAsFixed(
      t.amountPaisa % 100 == 0 ? 0 : 2,
    );
    _partsIncluded = t.partsIncluded;
    _note.text = t.note;
    _save = false;
  });

  Future<void> _send(int paisa) async {
    final draft = BidDraft(
      amountPaisa: paisa,
      partsIncluded: _partsIncluded,
      note: _note.text.trim(),
    );
    if (_save) {
      setState(() => _saving = true);
      try {
        await ref
            .read(providerApiProvider)
            .saveQuoteTemplate(
              QuoteTemplate(
                id: '',
                title: _title.text.trim(),
                categoryId: widget.categoryId,
                amountPaisa: paisa,
                partsIncluded: draft.partsIncluded,
                note: draft.note,
              ),
            );
        ref.invalidate(quoteTemplatesProvider);
      } on Object catch (e) {
        // The bid matters more than the saved quote; send it anyway.
        if (mounted) context.showError(e);
      }
    }
    if (mounted) Navigator.pop(context, draft);
  }

  @override
  Widget build(BuildContext context) {
    final paisa = _amount.text.toPaisa;
    final valid = paisa != null && paisa > 0;
    final saved =
        ref.watch(quoteTemplatesProvider).value ?? const <QuoteTemplate>[];
    final quotes = [
      for (final t in saved)
        if (t.suits(widget.categoryId)) t,
    ];
    final named = !_save || _title.text.trim().isNotEmpty;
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
              Text(tr('Your price'), style: context.text.headlineSmall),
              const SizedBox(height: AppTheme.gapXs),
              Text(
                tr('You can bid once, so include everything the job needs.'),
                style: context.text.bodyMedium!.copyWith(
                  color: context.palette.muted,
                ),
              ),
              if (quotes.isNotEmpty) ...[
                const SizedBox(height: AppTheme.gapMd),
                Text(tr('Your saved quotes'), style: context.text.labelLarge),
                const SizedBox(height: AppTheme.gapXs),
                Wrap(
                  spacing: AppTheme.gapXs,
                  runSpacing: AppTheme.gapXs,
                  children: [
                    for (final t in quotes)
                      ChoiceChip(
                        label: Text(
                          '${t.title} · ${t.amountPaisa.asRupeesShort}',
                        ),
                        selected: _picked == t.id,
                        onSelected: (_) => _use(t),
                      ),
                  ],
                ),
              ],
              const SizedBox(height: AppTheme.gapLg),
              TextField(
                controller: _amount,
                autofocus: quotes.isEmpty,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
                ],
                style: context.text.headlineSmall,
                decoration: InputDecoration(
                  prefixText: tr('Rs  '),
                  hintText: '0',
                ),
                onChanged: (_) => setState(() {
                  // A changed price is no longer the saved quote.
                  _picked = null;
                }),
              ),
              const SizedBox(height: AppTheme.gapSm),
              Text(
                valid
                    ? tr('You receive {0} after the {1}% platform fee.', [
                        providerTakeHome(paisa).asRupees,
                        commissionPercent,
                      ])
                    : tr('A {0}% platform fee applies when you are paid.', [
                        commissionPercent,
                      ]),
                style: context.text.bodySmall!.copyWith(
                  color: context.palette.muted,
                ),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  tr('Parts are included'),
                  style: context.text.titleSmall,
                ),
                subtitle: Text(
                  tr('Seekers trust an all-in price more.'),
                  style: context.text.bodySmall,
                ),
                value: _partsIncluded,
                onChanged: (on) => setState(() => _partsIncluded = on),
              ),
              TextField(
                controller: _note,
                minLines: 1,
                maxLines: 3,
                maxLength: 300,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(
                  hintText: tr(
                    'Add a note, such as when you can come (optional)',
                  ),
                ),
              ),
              if (_picked == null && saved.length < maxQuoteTemplates) ...[
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  value: _save,
                  onChanged: (on) => setState(() => _save = on ?? false),
                  title: Text(
                    tr('Save this price to reuse'),
                    style: context.text.titleSmall,
                  ),
                ),
                if (_save)
                  TextField(
                    controller: _title,
                    maxLength: 40,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: InputDecoration(
                      labelText: tr('Name'),
                      hintText: tr('Such as Tap washer change'),
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
              ],
              const SizedBox(height: AppTheme.gapSm),
              FilledButton(
                onPressed: valid && named && !_saving
                    ? () => _send(paisa)
                    : null,
                child: BusyLabel(tr('Send bid'), busy: _saving),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
