import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/widgets/glass_sheet.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../core/extensions/date_extensions.dart';
import '../../../core/extensions/money_extensions.dart';
import '../../../core/l10n/tr.dart';
import '../../../core/motion/motion.dart';
import '../../../core/motion/effects.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/service_icons.dart';
import '../../../core/widgets/ui.dart';
import '../../jobs/domain/categories.dart';
import '../../wallet/data/wallet_repository.dart';
import '../data/provider_api.dart';
import '../domain/provider_models.dart';
import 'provider_widgets.dart';

const _months = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

String _monthLabel(String yearMonth) {
  final parts = yearMonth.split('-');
  if (parts.length != 2) return yearMonth;
  return tr(_months[int.parse(parts[1]) - 1]);
}

class EarningsScreen extends ConsumerWidget {
  const EarningsScreen({super.key});

  Future<void> _withdraw(
    BuildContext context,
    WidgetRef ref,
    Earnings e,
  ) async {
    final sent = await showGlassSheet<bool>(
      context: context,
      isScrollControlled: true,
      constraints: const BoxConstraints(maxWidth: 560),
      builder: (_) => WithdrawSheet(
        availablePaisa: e.availablePaisa,
        minPaisa: e.minWithdrawalPaisa,
      ),
    );
    if (sent == true) {
      ref.invalidate(earningsProvider);
      ref.invalidate(walletProvider);
      if (context.mounted) {
        context.showMessage(
          tr('Request sent. We send withdrawals within two working days.'),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final value = ref.watch(earningsProvider);
    return ToolPage(
      title: tr('Earnings'),
      onRefresh: () => ref.refresh(earningsProvider.future),
      children: [
        ToolAsync(
          value: value,
          onRetry: () => ref.invalidate(earningsProvider),
          builder: (e) {
            final muted = context.text.bodySmall!.copyWith(
              color: context.palette.muted,
            );
            final canWithdraw =
                e.verified &&
                !e.hasWaitingWithdrawal &&
                e.availablePaisa >= e.minWithdrawalPaisa;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _Balance(e: e),
                const SizedBox(height: AppTheme.gapMd),
                FilledButton.icon(
                  onPressed: canWithdraw
                      ? () => _withdraw(context, ref, e)
                      : null,
                  icon: const Icon(Icons.account_balance_outlined),
                  label: Text(tr('Withdraw to bank or eSewa')),
                ),
                const SizedBox(height: AppTheme.gapSm),
                if (!e.verified)
                  InfoBanner(
                    tone: Tone.warning,
                    icon: Icons.badge_outlined,
                    title: tr('Verify your identity to withdraw'),
                    message: tr(
                      'We only send money to people we have checked. It '
                      'takes a few minutes to send your documents.',
                    ),
                  )
                else if (e.hasWaitingWithdrawal)
                  Text(
                    tr(
                      'You can ask for another withdrawal once this one is sent.',
                    ),
                    style: muted,
                    textAlign: TextAlign.center,
                  )
                else if (e.availablePaisa < e.minWithdrawalPaisa)
                  Text(
                    tr('The smallest withdrawal is {0}.', [
                      e.minWithdrawalPaisa.asRupeesShort,
                    ]),
                    style: muted,
                    textAlign: TextAlign.center,
                  ),
                if (!e.verified) ...[
                  const SizedBox(height: AppTheme.gapSm),
                  OutlinedButton(
                    onPressed: () => context.push('/provider/verify'),
                    child: Text(tr('Start the identity check')),
                  ),
                ],
                const SizedBox(height: AppTheme.gapXl),
                Row(
                  children: [
                    Expanded(
                      child: _Figure(
                        label: tr('This month'),
                        value: e.thisMonthPaisa.asRupeesShort,
                        note: tr('{0} jobs', [
                          e.months.isEmpty ? 0 : e.months.last.jobs,
                        ]),
                      ),
                    ),
                    const SizedBox(width: AppTheme.gapMd),
                    Expanded(
                      child: _Figure(
                        label: tr('All time'),
                        value: e.totalEarnedPaisa.asRupeesShort,
                        note: tr('{0} jobs', [e.jobsPaid]),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppTheme.gapMd),
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        tr('Earned each month'),
                        style: context.text.titleSmall,
                      ),
                      const SizedBox(height: AppTheme.gapMd),
                      MonthBars(months: e.months),
                    ],
                  ),
                ),
                const SizedBox(height: AppTheme.gapSm),
                Text(
                  tr('Platform fee paid so far: {0}', [
                    e.commissionPaidPaisa.asRupees,
                  ]),
                  style: muted,
                ),
                const SizedBox(height: AppTheme.gapMd),
                const StatementCard(),
                if (e.withdrawals.isNotEmpty) ...[
                  const SizedBox(height: AppTheme.gapXl),
                  SectionTitle(tr('Withdrawals')),
                  for (final w in e.withdrawals) _WithdrawalTile(w: w),
                ],
                const SizedBox(height: AppTheme.gapXl),
                SectionTitle(tr('Paid jobs')),
                if (e.payments.isEmpty)
                  Text(
                    tr('Finished jobs and what you earned appear here.'),
                    style: muted,
                  )
                else
                  AppCard(
                    padding: EdgeInsets.zero,
                    child: Column(
                      children: [
                        for (var i = 0; i < e.payments.length; i++) ...[
                          if (i > 0) const Divider(height: 1),
                          _PaymentTile(p: e.payments[i]),
                        ],
                      ],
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

class _Balance extends StatelessWidget {
  const _Balance({required this.e});

  final Earnings e;

  @override
  Widget build(BuildContext context) {
    const on = Colors.white;
    final soft = on.withValues(alpha: 0.85);
    return Container(
      padding: const EdgeInsets.all(AppTheme.gapXl),
      decoration: BoxDecoration(
        gradient: context.palette.hero,
        borderRadius: BorderRadius.circular(AppTheme.radiusLg),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(tr('Ready to withdraw'), style: TextStyle(color: soft)),
          const SizedBox(height: AppTheme.gapXs),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: CountUp(
              value: e.availablePaisa,
              format: (v) => v.round().asRupees,
              style: context.text.headlineLarge!.copyWith(color: on),
            ),
          ),
          const SizedBox(height: AppTheme.gapMd),
          Wrap(
            spacing: AppTheme.gapLg,
            runSpacing: AppTheme.gapXs,
            children: [
              Text(
                tr('On hold for current jobs: {0}', [
                  e.onHoldPaisa.asRupeesShort,
                ]),
                style: TextStyle(color: soft),
              ),
              if (e.withdrawingPaisa > 0)
                Text(
                  tr('Being sent: {0}', [e.withdrawingPaisa.asRupeesShort]),
                  style: TextStyle(color: soft),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Figure extends StatelessWidget {
  const _Figure({required this.label, required this.value, this.note});

  final String label;
  final String value;
  final String? note;

  @override
  Widget build(BuildContext context) {
    final muted = context.text.bodySmall!.copyWith(
      color: context.palette.muted,
    );
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: muted),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(value, style: context.text.titleLarge),
          ),
          if (note != null) Text(note!, style: muted),
        ],
      ),
    );
  }
}

/// One bar per month. A single series, so the card title names it and each
/// bar has a tooltip with the exact amount.
class MonthBars extends StatelessWidget {
  const MonthBars({required this.months, super.key});

  final List<EarningsMonth> months;

  @override
  Widget build(BuildContext context) {
    final top = months.fold(0, (a, m) => m.earnedPaisa > a ? m.earnedPaisa : a);
    final muted = context.text.labelSmall!.copyWith(
      color: context.palette.muted,
    );
    return SizedBox(
      height: 150,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (final (i, m) in months.indexed)
            Expanded(
              child: Tooltip(
                message: '${_monthLabel(m.month)}: ${m.earnedPaisa.asRupees}',
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        child: Align(
                          alignment: Alignment.bottomCenter,
                          // Bars rise one after another; the latest month is
                          // brightest, the rest a softer shade.
                          child: TweenAnimationBuilder<double>(
                            tween: Tween(
                              begin: Motion.reduced(context) ? null : 0,
                              end: top == 0 ? 0 : m.earnedPaisa / top,
                            ),
                            duration: Motion.slow + Motion.fast * i * 0.5,
                            curve: Curves.easeOutBack,
                            builder: (_, h, _) => FractionallySizedBox(
                              heightFactor: h.clamp(0.0, 1.05),
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  gradient: m.earnedPaisa == 0
                                      ? null
                                      : LinearGradient(
                                          begin: Alignment.topCenter,
                                          end: Alignment.bottomCenter,
                                          colors: [
                                            context.colors.primary.withValues(
                                              alpha: i == months.length - 1
                                                  ? 1
                                                  : 0.55,
                                            ),
                                            context.colors.primary.withValues(
                                              alpha: i == months.length - 1
                                                  ? 0.75
                                                  : 0.35,
                                            ),
                                          ],
                                        ),
                                  borderRadius: const BorderRadius.vertical(
                                    top: Radius.circular(6),
                                  ),
                                ),
                                child: const SizedBox.expand(),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    Divider(height: 1, color: context.palette.line),
                    const SizedBox(height: AppTheme.gapXs),
                    Text(_monthLabel(m.month), style: muted),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _WithdrawalTile extends StatelessWidget {
  const _WithdrawalTile({required this.w});

  final Withdrawal w;

  @override
  Widget build(BuildContext context) {
    final muted = context.text.bodySmall!.copyWith(
      color: context.palette.muted,
    );
    final (label, tone) = switch (w.status) {
      WithdrawalStatus.paid => (tr('Sent'), Tone.success),
      WithdrawalStatus.rejected => (tr('Returned to wallet'), Tone.danger),
      _ => (tr('Being sent'), Tone.warning),
    };
    final detail = switch (w.status) {
      WithdrawalStatus.paid => tr('Reference: {0}', [w.reference]),
      WithdrawalStatus.rejected => w.reason,
      _ => tr('Asked {0}', [w.createdAt.timeAgo()]),
    };
    return Padding(
      padding: const EdgeInsets.only(bottom: AppTheme.gapSm),
      child: AppCard(
        padding: const EdgeInsets.all(AppTheme.gapMd),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(w.amountPaisa.asRupees, style: context.text.titleMedium),
                  Text(w.destination.summary, style: muted),
                  Text(detail, style: muted),
                ],
              ),
            ),
            Pill(label: label, tone: tone),
          ],
        ),
      ),
    );
  }
}

class _PaymentTile extends StatelessWidget {
  const _PaymentTile({required this.p});

  final JobPayment p;

  @override
  Widget build(BuildContext context) {
    final muted = context.text.bodySmall!.copyWith(
      color: context.palette.muted,
    );
    return ListTile(
      onTap: () => context.push('/jobs/${p.jobId}'),
      leading: ServiceGlyph(categoryId: p.categoryId, size: 40),
      title: Text(categoryOf(p.categoryId).name),
      subtitle: Text(
        tr('Price {0}, fee {1} · {2}', [
          p.pricePaisa.asRupeesShort,
          p.commissionPaisa.asRupees,
          p.at.timeAgo(),
        ]),
        style: muted,
      ),
      trailing: Text(
        '+${p.earnedPaisa.asRupees}',
        style: context.text.titleSmall!.copyWith(
          color: context.palette.tone(Tone.success).foreground,
        ),
      ),
    );
  }
}

/// Asks how much to withdraw and where to send it.
class WithdrawSheet extends ConsumerStatefulWidget {
  const WithdrawSheet({
    required this.availablePaisa,
    required this.minPaisa,
    this.leftPaisa,
    this.title,
    super.key,
  });

  final int availablePaisa;
  final int minPaisa;

  /// What can still go out in 30 days without an identity check, if capped.
  final int? leftPaisa;

  /// Defaults to "Withdraw earnings".
  final String? title;

  @override
  ConsumerState<WithdrawSheet> createState() => _WithdrawSheetState();
}

class _WithdrawSheetState extends ConsumerState<WithdrawSheet> {
  final _form = GlobalKey<FormState>();
  late final _amount = TextEditingController(
    text: (widget.availablePaisa ~/ 100).toString(),
  );
  final _bank = TextEditingController();
  final _name = TextEditingController();
  final _number = TextEditingController();
  final _wallet = TextEditingController();
  var _method = PayoutMethod.esewa;
  var _busy = false;

  @override
  void dispose() {
    for (final c in [_amount, _bank, _name, _number, _wallet]) {
      c.dispose();
    }
    super.dispose();
  }

  String? _amountError(String? text) {
    final paisa = (text ?? '').toPaisa;
    if (paisa == null) return tr('Enter an amount in rupees');
    if (paisa < widget.minPaisa) {
      return tr('The smallest withdrawal is {0}.', [
        widget.minPaisa.asRupeesShort,
      ]);
    }
    if (paisa > widget.availablePaisa) {
      return tr('You have {0} to withdraw', [widget.availablePaisa.asRupees]);
    }
    final left = widget.leftPaisa;
    if (left != null && paisa > left) {
      return tr(
        'Without an identity check you can withdraw {0} more this month',
        [left.asRupees],
      );
    }
    return null;
  }

  String? _required(String? text) =>
      (text ?? '').trim().length < 2 ? tr('Required') : null;

  Future<void> _send() async {
    if (!_form.currentState!.validate()) return;
    final dest = _method == PayoutMethod.bank
        ? PayoutDestination(
            method: _method,
            bankName: _bank.text.trim(),
            accountName: _name.text.trim(),
            accountNumber: _number.text.trim(),
          )
        : PayoutDestination(
            method: _method,
            accountName: _name.text.trim(),
            walletId: _wallet.text.trim(),
          );
    setState(() => _busy = true);
    try {
      await ref.read(providerApiProvider).withdraw(_amount.text.toPaisa!, dest);
      if (mounted) Navigator.pop(context, true);
    } catch (error) {
      if (mounted) context.showError(error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final digits = [FilteringTextInputFormatter.digitsOnly];
    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppTheme.gapXl,
        AppTheme.gapXl,
        AppTheme.gapXl,
        AppTheme.gapXl + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Form(
        key: _form,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                widget.title ?? tr('Withdraw earnings'),
                style: context.text.titleLarge,
              ),
              const SizedBox(height: AppTheme.gapLg),
              TextFormField(
                controller: _amount,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: InputDecoration(
                  labelText: tr('Amount (Rs)'),
                  helperText: tr('Available: {0}', [
                    widget.availablePaisa.asRupees,
                  ]),
                ),
                validator: _amountError,
              ),
              const SizedBox(height: AppTheme.gapLg),
              SegmentedButton<String>(
                segments: [
                  const ButtonSegment(
                    value: PayoutMethod.esewa,
                    label: Text('eSewa'),
                  ),
                  const ButtonSegment(
                    value: PayoutMethod.khalti,
                    label: Text('Khalti'),
                  ),
                  ButtonSegment(
                    value: PayoutMethod.bank,
                    label: Text(tr('Bank')),
                  ),
                ],
                selected: {_method},
                onSelectionChanged: (s) => setState(() => _method = s.first),
              ),
              const SizedBox(height: AppTheme.gapLg),
              if (_method == PayoutMethod.bank) ...[
                TextFormField(
                  controller: _bank,
                  decoration: InputDecoration(labelText: tr('Bank name')),
                  validator: _required,
                ),
                const SizedBox(height: AppTheme.gapMd),
                TextFormField(
                  controller: _number,
                  keyboardType: TextInputType.number,
                  inputFormatters: digits,
                  decoration: InputDecoration(labelText: tr('Account number')),
                  validator: (t) => RegExp(r'^\d{6,20}$').hasMatch(t ?? '')
                      ? null
                      : tr('Account numbers are 6 to 20 digits'),
                ),
              ] else
                TextFormField(
                  controller: _wallet,
                  keyboardType: TextInputType.phone,
                  inputFormatters: [
                    ...digits,
                    LengthLimitingTextInputFormatter(10),
                  ],
                  decoration: InputDecoration(
                    labelText: tr('eWallet mobile number'),
                  ),
                  validator: (t) => RegExp(r'^9[78]\d{8}$').hasMatch(t ?? '')
                      ? null
                      : tr(
                          'Enter a 10-digit mobile number starting with 97 or 98',
                        ),
                ),
              const SizedBox(height: AppTheme.gapMd),
              TextFormField(
                controller: _name,
                textCapitalization: TextCapitalization.words,
                decoration: InputDecoration(
                  labelText: tr('Name on the account'),
                  helperText: tr('Must match your citizenship card'),
                ),
                validator: _required,
              ),
              const SizedBox(height: AppTheme.gapXl),
              FilledButton(
                onPressed: _busy ? null : _send,
                child: Text(tr('Send request')),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The months a statement can be downloaded for, newest first: this month
/// and the eleven before it, as "2026-11".
List<String> statementMonths(DateTime now) => [
  for (var i = 0; i < 12; i++)
    () {
      final m = DateTime(now.year, now.month - i);
      return '${m.year}-${m.month.toString().padLeft(2, '0')}';
    }(),
];

/// "Nov 2026".
String statementMonthLabel(String yearMonth) =>
    '${_monthLabel(yearMonth)} ${yearMonth.split('-').first}';

/// Downloads a month's earnings as a PDF, for the provider's records or a
/// loan application.
class StatementCard extends ConsumerStatefulWidget {
  const StatementCard({super.key});

  @override
  ConsumerState<StatementCard> createState() => _StatementCardState();
}

class _StatementCardState extends ConsumerState<StatementCard> {
  final _months = statementMonths(DateTime.now());
  late var _month = _months.first;
  var _busy = false;

  Future<void> _download() async {
    setState(() => _busy = true);
    try {
      final link = await ref.read(providerApiProvider).statementLink(_month);
      final opened = await launchUrl(
        link,
        mode: LaunchMode.externalApplication,
        webOnlyWindowName: '_blank',
      );
      if (!opened && mounted) {
        context.showMessage(tr('Could not open the statement. Try again.'));
      }
    } on Object catch (e) {
      if (mounted) context.showError(e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const IconTile(icon: Icons.picture_as_pdf_outlined),
              const SizedBox(width: AppTheme.gapMd),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      tr('Monthly statement'),
                      style: context.text.titleSmall,
                    ),
                    Text(
                      tr(
                        'A PDF of the payments you received and the '
                        'withdrawals sent to you, for your records or a loan.',
                      ),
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
          Wrap(
            spacing: AppTheme.gapSm,
            runSpacing: AppTheme.gapSm,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              DropdownButton<String>(
                value: _month,
                onChanged: _busy
                    ? null
                    : (m) => setState(() => _month = m ?? _month),
                items: [
                  for (final m in _months)
                    DropdownMenuItem(
                      value: m,
                      child: Text(statementMonthLabel(m)),
                    ),
                ],
              ),
              FilledButton.tonalIcon(
                onPressed: _busy ? null : _download,
                icon: const Icon(Icons.download_rounded),
                label: BusyLabel(tr('Download PDF'), busy: _busy),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
