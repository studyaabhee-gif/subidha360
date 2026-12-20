import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/extensions/context_extensions.dart';
import '../../../core/extensions/money_extensions.dart';
import '../../../core/l10n/tr.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/glass_sheet.dart';
import '../../../core/widgets/ui.dart';
import '../../jobs/domain/categories.dart';
import '../data/provider_api.dart';
import '../domain/provider_models.dart';

/// "Rs 800 · Plumbing · Parts included".
String quoteSummary(QuoteTemplate t) => [
  t.amountPaisa.asRupeesShort,
  t.categoryId == 0 ? tr('Any service') : categoryOf(t.categoryId).name,
  if (t.partsIncluded) tr('Parts included'),
].join(' · ');

/// Prices a provider gives often, to fill a bid in one tap.
class QuotesScreen extends ConsumerWidget {
  const QuotesScreen({super.key});

  Future<void> _edit(BuildContext context, [QuoteTemplate? quote]) =>
      showGlassSheet<void>(
        context: context,
        isScrollControlled: true,
        constraints: const BoxConstraints(maxWidth: 560),
        builder: (_) => QuoteSheet(quote: quote),
      );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final quotes = ref.watch(quoteTemplatesProvider);
    final full = (quotes.value?.length ?? 0) >= maxQuoteTemplates;
    return Scaffold(
      appBar: AppBar(title: Text(tr('Saved quotes'))),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: switch (quotes) {
            AsyncData(:final value) when value.isEmpty => EmptyState(
              icon: Icons.sell_outlined,
              title: tr('No saved quotes yet'),
              message: tr(
                'Save prices you give often, such as a tap washer change, '
                'then fill a bid in one tap.',
              ),
              action: FilledButton.icon(
                onPressed: () => _edit(context),
                icon: const Icon(Icons.add_rounded),
                label: Text(tr('Add a quote')),
              ),
            ),
            AsyncData(:final value) => ListView(
              padding: const EdgeInsets.all(AppTheme.gapLg),
              children: [
                Text(
                  full
                      ? tr(
                          'You have {0} saved quotes, the most you can keep. '
                          'Delete one to add another.',
                          [maxQuoteTemplates],
                        )
                      : tr(
                          'They show when you bid on a job of the same '
                          'service. You can still change the price.',
                        ),
                  style: context.text.bodyMedium!.copyWith(
                    color: context.palette.muted,
                  ),
                ),
                if (!full) ...[
                  const SizedBox(height: AppTheme.gapMd),
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: FilledButton.icon(
                      onPressed: () => _edit(context),
                      icon: const Icon(Icons.add_rounded),
                      label: Text(tr('Add a quote')),
                    ),
                  ),
                ],
                const SizedBox(height: AppTheme.gapLg),
                for (final q in value)
                  _QuoteCard(quote: q, onTap: () => _edit(context, q)),
              ],
            ),
            AsyncError() => EmptyState(
              icon: Icons.cloud_off_rounded,
              title: tr("Couldn't load your saved quotes"),
              message: tr('Check your connection and try again.'),
              action: OutlinedButton(
                onPressed: () => ref.invalidate(quoteTemplatesProvider),
                child: Text(tr('Try again')),
              ),
            ),
            _ => const Padding(
              padding: EdgeInsets.all(AppTheme.gapLg),
              child: SkeletonCards(count: 3),
            ),
          },
        ),
      ),
    );
  }
}

class _QuoteCard extends StatelessWidget {
  const _QuoteCard({required this.quote, required this.onTap});

  final QuoteTemplate quote;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final muted = context.text.bodySmall!.copyWith(
      color: context.palette.muted,
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: AppTheme.gapSm),
      child: AppCard(
        onTap: onTap,
        child: Row(
          children: [
            const IconTile(icon: Icons.sell_outlined),
            const SizedBox(width: AppTheme.gapMd),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(quote.title, style: context.text.titleSmall),
                  Text(quoteSummary(quote), style: muted),
                  if (quote.note.isNotEmpty)
                    Text(
                      quote.note,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: muted,
                    ),
                ],
              ),
            ),
            Icon(Icons.edit_outlined, color: context.palette.muted, size: 20),
          ],
        ),
      ),
    );
  }
}

/// Adds a saved quote, or changes or deletes [quote].
class QuoteSheet extends ConsumerStatefulWidget {
  const QuoteSheet({this.quote, super.key});

  final QuoteTemplate? quote;

  @override
  ConsumerState<QuoteSheet> createState() => _QuoteSheetState();
}

class _QuoteSheetState extends ConsumerState<QuoteSheet> {
  late final _title = TextEditingController(text: widget.quote?.title);
  late final _amount = TextEditingController(
    text: switch (widget.quote?.amountPaisa) {
      null => '',
      final p => (p / 100).toStringAsFixed(p % 100 == 0 ? 0 : 2),
    },
  );
  late final _note = TextEditingController(text: widget.quote?.note);
  late var _category = widget.quote?.categoryId ?? 0;
  late var _parts = widget.quote?.partsIncluded ?? false;
  var _busy = false;

  @override
  void dispose() {
    _title.dispose();
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action) async {
    setState(() => _busy = true);
    try {
      await action();
      ref.invalidate(quoteTemplatesProvider);
      if (mounted) Navigator.pop(context);
    } on Object catch (e) {
      if (mounted) context.showError(e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _save(int paisa) => _run(
    () => ref
        .read(providerApiProvider)
        .saveQuoteTemplate(
          QuoteTemplate(
            id: '',
            title: _title.text.trim(),
            categoryId: _category,
            amountPaisa: paisa,
            partsIncluded: _parts,
            note: _note.text.trim(),
          ),
          id: widget.quote?.id,
        ),
  );

  Future<void> _delete() async {
    final yes = await context.confirm(
      title: tr('Delete this quote?'),
      message: tr('Bids you already sent with it do not change.'),
      action: tr('Delete'),
    );
    if (yes) {
      await _run(
        () =>
            ref.read(providerApiProvider).deleteQuoteTemplate(widget.quote!.id),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final mine =
        ref.watch(myProviderStateProvider).value?.categoryIds ?? const [];
    final services = {
      for (final c in serviceCategories)
        if (mine.isEmpty || mine.contains(c.id)) c.id: c.name,
      // Keep a service the provider no longer offers, so editing keeps it.
      if (_category != 0) _category: categoryOf(_category).name,
    };
    final paisa = _amount.text.toPaisa;
    final valid = _title.text.trim().isNotEmpty && paisa != null && paisa > 0;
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
                widget.quote == null
                    ? tr('New saved quote')
                    : tr('Saved quote'),
                style: context.text.headlineSmall,
              ),
              const SizedBox(height: AppTheme.gapLg),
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
              const SizedBox(height: AppTheme.gapSm),
              TextField(
                controller: _amount,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
                ],
                decoration: InputDecoration(
                  labelText: tr('Price'),
                  prefixText: tr('Rs  '),
                ),
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: AppTheme.gapMd),
              DropdownButtonFormField<int>(
                initialValue: _category,
                isExpanded: true,
                decoration: InputDecoration(labelText: tr('Show it for')),
                items: [
                  DropdownMenuItem(value: 0, child: Text(tr('Any service'))),
                  for (final MapEntry(:key, :value) in services.entries)
                    DropdownMenuItem(value: key, child: Text(value)),
                ],
                onChanged: (v) => setState(() => _category = v ?? 0),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  tr('Parts are included'),
                  style: context.text.titleSmall,
                ),
                value: _parts,
                onChanged: (on) => setState(() => _parts = on),
              ),
              TextField(
                controller: _note,
                minLines: 1,
                maxLines: 3,
                maxLength: 300,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(
                  labelText: tr('Note for the customer (optional)'),
                ),
              ),
              const SizedBox(height: AppTheme.gapSm),
              FilledButton(
                onPressed: valid && !_busy ? () => _save(paisa) : null,
                child: BusyLabel(tr('Save'), busy: _busy),
              ),
              if (widget.quote != null) ...[
                const SizedBox(height: AppTheme.gapSm),
                TextButton(
                  onPressed: _busy ? null : _delete,
                  style: TextButton.styleFrom(
                    foregroundColor: context.palette
                        .tone(Tone.danger)
                        .foreground,
                  ),
                  child: Text(tr('Delete')),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
