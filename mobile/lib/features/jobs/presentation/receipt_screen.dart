import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/extensions/context_extensions.dart';
import '../../../core/extensions/money_extensions.dart';
import '../../../core/l10n/tr.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/ui.dart';
import '../data/job_repository.dart';
import '../domain/categories.dart';
import '../domain/receipt.dart';
import 'receipt_print.dart';

final receiptProvider = FutureProvider.autoDispose.family<Receipt, String>(
  (ref, jobId) => ref.watch(jobRepositoryProvider).receipt(jobId),
);

String _date(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// The lines of a receipt, shared by the screen and the printed page so the
/// two never disagree.
List<(String, String, {bool strong})> receiptLines(Receipt r) {
  if (!r.isProviderCopy) {
    return [
      (tr('Paid into escrow'), r.paidPaisa.asRupees, strong: false),
      if (r.refundedPaisa > 0)
        (tr('Refunded to you'), '-${r.refundedPaisa.asRupees}', strong: false),
      (tr('Total paid for the job'), r.chargedPaisa.asRupees, strong: true),
    ];
  }
  return [
    (tr('Job amount'), (r.providerPaisa + r.feePaisa).asRupees, strong: false),
    if (r.isTaxInvoice) ...[
      (
        tr('Service fee before VAT'),
        '-${r.feeExVatPaisa.asRupees}',
        strong: false,
      ),
      (tr('VAT 13%'), '-${r.vatPaisa.asRupees}', strong: false),
    ] else if (r.feePaisa > 0)
      (tr('Service fee'), '-${r.feePaisa.asRupees}', strong: false),
    (tr('You received'), r.providerPaisa.asRupees, strong: true),
  ];
}

String receiptTitle(Receipt r) =>
    r.isTaxInvoice ? tr('Tax invoice') : tr('Receipt');

/// A plain HTML copy of the receipt, for printing or saving as a PDF.
String receiptHtml(Receipt r) {
  const esc = HtmlEscape();
  String e(String s) => esc.convert(s);
  final company = [
    if (r.companyName.isNotEmpty) '<strong>${e(r.companyName)}</strong>',
    if (r.address.isNotEmpty) e(r.address),
    if (r.pan.isNotEmpty)
      '${e(r.vatRegistered ? tr('VAT no.') : tr('PAN'))} ${e(r.pan)}',
    if (r.registrationNo.isNotEmpty)
      '${e(tr('Reg. no.'))} ${e(r.registrationNo)}',
    if (r.email.isNotEmpty) e(r.email),
  ].join('<br>');
  final rows = [
    for (final (label, value, strong: strong) in receiptLines(r))
      '<tr${strong ? ' class="total"' : ''}><td>${e(label)}</td><td>${e(value)}</td></tr>',
  ].join();
  return '''<!DOCTYPE html>
<html><head><meta charset="utf-8"><title>${e(receiptTitle(r))} ${e(r.number)}</title>
<style>
body{font-family:system-ui,sans-serif;max-width:640px;margin:32px auto;color:#1b1b1b;padding:0 16px}
h1{font-size:22px;margin:0 0 4px}.muted{color:#666;font-size:13px}
table{width:100%;border-collapse:collapse;margin-top:24px}td{padding:8px 0;border-bottom:1px solid #ddd}
td:last-child{text-align:right;font-variant-numeric:tabular-nums}.total td{font-weight:700;border-bottom:2px solid #1b1b1b}
.meta{display:flex;justify-content:space-between;gap:24px;margin-top:24px;font-size:14px}
</style></head>
<body onload="print()">
<h1>${e(receiptTitle(r))}</h1>
<div class="muted">${e(r.number)} · ${e(_date(r.issuedAt))}</div>
<div class="meta"><div>$company</div>
<div>${e(tr('Customer'))}: ${e(r.customer)}<br>${e(tr('Provider'))}: ${e(r.provider)}</div></div>
<p>${e(categoryOf(r.categoryId).name)}${r.description.isEmpty ? '' : ' · ${e(r.description)}'}</p>
<table>$rows</table>
<p class="muted">${e(receiptNote(r))}</p>
</body></html>''';
}

String receiptNote(Receipt r) => r.isProviderCopy
    ? tr(
        'The service fee is what Subidha360 keeps for arranging the job. The work itself is between you and the customer.',
      )
    : tr(
        'Payment was held safely by Subidha360 and released to the provider when the job was confirmed.',
      );

/// The receipt for a finished or refunded job.
class ReceiptScreen extends ConsumerWidget {
  const ReceiptScreen({required this.jobId, super.key});

  final String jobId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final value = ref.watch(receiptProvider(jobId));
    final receipt = value.value;
    return Scaffold(
      appBar: AppBar(
        title: Text(receipt == null ? tr('Receipt') : receiptTitle(receipt)),
        actions: [
          if (receipt != null && canPrintReceipt)
            IconButton(
              tooltip: tr('Print or save as PDF'),
              onPressed: () => printReceipt(receiptHtml(receipt)),
              icon: const Icon(Icons.print_rounded),
            ),
        ],
      ),
      body: switch (value) {
        AsyncData(:final value) => _ReceiptBody(value),
        AsyncError(:final error) => Center(
          child: EmptyState(
            icon: Icons.receipt_long_rounded,
            title: error is ApiException && error.code == 'not_settled'
                ? tr('No receipt yet')
                : tr('Could not load the receipt'),
            message: error is ApiException && error.code == 'not_settled'
                ? tr(
                    'A receipt is ready once the payment is released or refunded.',
                  )
                : ApiException.from(error).message,
            action: error is ApiException && error.code == 'not_settled'
                ? null
                : OutlinedButton(
                    onPressed: () => ref.invalidate(receiptProvider(jobId)),
                    child: Text(tr('Try again')),
                  ),
          ),
        ),
        _ => const Center(child: CircularProgressIndicator()),
      },
    );
  }
}

class _ReceiptBody extends StatelessWidget {
  const _ReceiptBody(this.r);

  final Receipt r;

  @override
  Widget build(BuildContext context) {
    final muted = context.text.bodySmall!.copyWith(
      color: context.palette.muted,
    );
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640),
        child: ListView(
          padding: const EdgeInsets.all(AppTheme.gapLg),
          children: [
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      const BrandMark(size: 40),
                      const SizedBox(width: AppTheme.gapMd),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              receiptTitle(r),
                              style: context.text.titleLarge,
                            ),
                            Text(
                              '${r.number} · ${_date(r.issuedAt)}',
                              style: muted,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppTheme.gapLg),
                  if (r.companyName.isNotEmpty)
                    Text(r.companyName, style: context.text.titleSmall),
                  for (final line in [
                    r.address,
                    if (r.pan.isNotEmpty)
                      '${r.vatRegistered ? tr('VAT no.') : tr('PAN')} ${r.pan}',
                    if (r.registrationNo.isNotEmpty)
                      '${tr('Reg. no.')} ${r.registrationNo}',
                    r.email,
                  ])
                    if (line.isNotEmpty) Text(line, style: muted),
                  const SizedBox(height: AppTheme.gapLg),
                  _Line(tr('Customer'), r.customer),
                  _Line(tr('Provider'), r.provider),
                  _Line(tr('Service'), categoryOf(r.categoryId).name),
                  if (r.description.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: AppTheme.gapSm),
                      child: Text(r.description, style: muted),
                    ),
                  const Divider(height: AppTheme.gapXl * 2),
                  for (final (label, value, strong: strong) in receiptLines(r))
                    _Line(label, value, strong: strong),
                  const SizedBox(height: AppTheme.gapLg),
                  Text(receiptNote(r), style: muted),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Line extends StatelessWidget {
  const _Line(this.label, this.value, {this.strong = false});

  final String label;
  final String value;
  final bool strong;

  @override
  Widget build(BuildContext context) {
    final style = strong
        ? context.text.titleMedium!.copyWith(fontWeight: FontWeight.w700)
        : context.text.bodyMedium;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppTheme.gapSm / 2),
      child: Row(
        children: [
          Expanded(child: Text(label, style: style)),
          Text(
            value,
            style: style?.copyWith(
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}
