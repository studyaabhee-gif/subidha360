import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/extensions/context_extensions.dart';
import '../../../core/extensions/money_extensions.dart';
import '../../../core/l10n/tr.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/theme/app_theme.dart';
import '../data/wallet_repository.dart';

/// Amounts offered with one tap, in rupees.
const _quickAmounts = [500, 1000, 2000, 5000];

/// Asks how much to add and through which service, and starts the payment.
/// Pops with the new top-up and the page to pay on.
class AddMoneySheet extends ConsumerStatefulWidget {
  const AddMoneySheet({super.key});

  @override
  ConsumerState<AddMoneySheet> createState() => _AddMoneySheetState();
}

class _AddMoneySheetState extends ConsumerState<AddMoneySheet> {
  final _form = GlobalKey<FormState>();
  final _amount = TextEditingController(text: '1000');
  String? _method;
  var _busy = false;

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  String? _amountError(String? text, TopUpOptions options) {
    final paisa = (text ?? '').toPaisa;
    if (paisa == null) return tr('Enter an amount in rupees');
    if (paisa % 100 != 0) return tr('Enter whole rupees');
    if (paisa < options.minPaisa || paisa > options.maxPaisa) {
      return tr('Add between {0} and {1}', [
        options.minPaisa.asRupeesShort,
        options.maxPaisa.asRupeesShort,
      ]);
    }
    return null;
  }

  Future<void> _start(String method) async {
    if (!_form.currentState!.validate()) return;
    setState(() => _busy = true);
    try {
      final started = await ref
          .read(walletRepositoryProvider)
          .beginTopUp(method, _amount.text.toPaisa!);
      if (mounted) Navigator.pop(context, started);
    } catch (error) {
      if (mounted) context.showError(error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final options = ref.watch(topUpOptionsProvider);
    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppTheme.gapXl,
        AppTheme.gapXl,
        AppTheme.gapXl,
        AppTheme.gapXl + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: switch (options) {
        AsyncData(:final value) when value.methods.isEmpty => Text(
          tr('Adding money is switched off for now.'),
        ),
        AsyncData(:final value) => _body(context, value),
        AsyncError(:final error) => Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(ApiException.from(error).message),
            const SizedBox(height: AppTheme.gapMd),
            OutlinedButton(
              onPressed: () => ref.invalidate(topUpOptionsProvider),
              child: Text(tr('Try again')),
            ),
          ],
        ),
        _ => const SizedBox(
          height: 160,
          child: Center(child: CircularProgressIndicator()),
        ),
      },
    );
  }

  Widget _body(BuildContext context, TopUpOptions options) {
    final method = _method ?? options.methods.first;
    return Form(
      key: _form,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(tr('Add money'), style: context.text.titleLarge),
            const SizedBox(height: AppTheme.gapXs),
            Text(
              tr(
                'You pay on the eSewa or Khalti page. The money shows here as '
                'soon as they confirm it.',
              ),
              style: context.text.bodyMedium!.copyWith(
                color: context.palette.muted,
              ),
            ),
            const SizedBox(height: AppTheme.gapLg),
            TextFormField(
              controller: _amount,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: InputDecoration(labelText: tr('Amount (Rs)')),
              validator: (t) => _amountError(t, options),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: AppTheme.gapSm),
            Wrap(
              spacing: AppTheme.gapSm,
              runSpacing: AppTheme.gapSm,
              children: [
                for (final rupees in _quickAmounts)
                  ChoiceChip(
                    label: Text((rupees * 100).asRupeesShort),
                    selected: _amount.text == '$rupees',
                    onSelected: (_) => setState(() => _amount.text = '$rupees'),
                  ),
              ],
            ),
            if (options.methods.length > 1) ...[
              const SizedBox(height: AppTheme.gapLg),
              Text(tr('Pay with'), style: context.text.labelLarge),
              const SizedBox(height: AppTheme.gapSm),
              SegmentedButton<String>(
                segments: [
                  for (final m in options.methods)
                    ButtonSegment(value: m, label: Text(gatewayName(m))),
                ],
                selected: {method},
                onSelectionChanged: (s) => setState(() => _method = s.first),
              ),
            ],
            const SizedBox(height: AppTheme.gapXl),
            FilledButton(
              onPressed: _busy ? null : () => _start(method),
              child: _busy
                  ? const SizedBox.square(
                      dimension: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text(tr('Continue to {0}', [gatewayName(method)])),
            ),
          ],
        ),
      ),
    );
  }
}
