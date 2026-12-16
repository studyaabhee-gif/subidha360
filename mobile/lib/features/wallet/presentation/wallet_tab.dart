import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/widgets/brand_refresh.dart';
import '../../../core/l10n/tr.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../core/extensions/layout_extensions.dart';
import '../../../core/extensions/date_extensions.dart';
import '../../../core/extensions/money_extensions.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/motion/celebrate.dart';
import '../../../core/motion/effects.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/photo.dart';
import '../../../core/widgets/ui.dart';
import '../../home/presentation/dashboard_widgets.dart';
import '../../../core/widgets/glass_sheet.dart';
import '../../provider/presentation/earnings_screen.dart';
import '../data/wallet_repository.dart';
import '../domain/wallet.dart';

/// Which wallet movements to list.
enum _Show { all, moneyIn, moneyOut }

class WalletTab extends ConsumerStatefulWidget {
  const WalletTab({super.key});

  @override
  ConsumerState<WalletTab> createState() => _WalletTabState();
}

class _WalletTabState extends ConsumerState<WalletTab> {
  var _show = _Show.all;

  Future<void> _testTopUp(BuildContext context, WidgetRef ref) async {
    try {
      await ref.read(walletRepositoryProvider).devTopUp(100000);
      ref.invalidate(walletProvider);
      if (context.mounted) {
        showSuccess(
          context,
          message: tr('Money added'),
          kind: SuccessKind.lock,
        );
      }
    } catch (error) {
      if (context.mounted) context.showError(error);
    }
  }

  Future<void> _withdraw(BuildContext context, int balance) async {
    WithdrawalLimits limits;
    try {
      limits = await ref.read(withdrawalLimitsProvider.future);
    } catch (error) {
      if (context.mounted) context.showError(error);
      return;
    }
    if (!context.mounted) return;
    if (balance < limits.minPaisa) {
      context.showMessage(
        tr('The smallest withdrawal is {0}.', [limits.minPaisa.asRupeesShort]),
        tone: Tone.warning,
      );
      return;
    }
    final sent = await showGlassSheet<bool>(
      context: context,
      isScrollControlled: true,
      constraints: const BoxConstraints(maxWidth: 560),
      builder: (_) => WithdrawSheet(
        availablePaisa: balance,
        minPaisa: limits.minPaisa,
        leftPaisa: limits.leftPaisa,
        title: tr('Withdraw from your wallet'),
      ),
    );
    ref
      ..invalidate(walletProvider)
      ..invalidate(withdrawalLimitsProvider);
    if (sent == true && context.mounted) {
      showSuccess(
        context,
        message: tr('Withdrawal requested. We send it within 2 working days.'),
      );
    }
  }

  /// The history, newest first, under a heading for each month.
  List<Widget> _history(List<WalletTransaction> all) {
    final rows = all.where(
      (t) => switch (_show) {
        _Show.all => true,
        _Show.moneyIn => t.amountPaisa > 0,
        _Show.moneyOut => t.amountPaisa < 0,
      },
    );
    final byMonth = <String, List<WalletTransaction>>{};
    for (final t in rows) {
      final d = t.createdAt.toLocal();
      byMonth.putIfAbsent(monthTitle(d), () => []).add(t);
    }
    if (byMonth.isEmpty) {
      return [
        Padding(
          padding: const EdgeInsets.all(AppTheme.gapLg),
          child: Text(
            tr('Nothing to show.'),
            textAlign: TextAlign.center,
            style: TextStyle(color: context.palette.muted),
          ),
        ),
      ];
    }
    return [
      for (final MapEntry(key: month, value: items) in byMonth.entries) ...[
        SectionTitle(
          month,
          trailing: tr('{0} in · {1} out', [
            items
                .where((t) => t.amountPaisa > 0)
                .fold(0, (s, t) => s + t.amountPaisa)
                .asRupeesShort,
            items
                .where((t) => t.amountPaisa < 0)
                .fold(0, (s, t) => s - t.amountPaisa)
                .asRupeesShort,
          ]),
        ),
        AppCard(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              for (var i = 0; i < items.length; i++) ...[
                if (i > 0) const Divider(indent: 70),
                _TransactionRow(item: items[i]),
              ],
            ],
          ),
        ),
        const SizedBox(height: AppTheme.gapLg),
      ],
    ];
  }

  /// Phones stack the summary above the history. Wide screens put them side
  /// by side, so the history doesn't stretch into very long rows.
  List<Widget> _columns(
    BuildContext context,
    List<Widget> summary,
    List<Widget> history,
  ) {
    if (!context.isWide) {
      return [...summary, const SizedBox(height: AppTheme.gapXl), ...history];
    }
    return [
      Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1120),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: 5,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: summary,
                ),
              ),
              const SizedBox(width: AppTheme.gapXl),
              Expanded(
                flex: 7,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: history,
                ),
              ),
            ],
          ),
        ),
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final wallet = ref.watch(walletProvider);
    final moneyIn = wallet.value?.transactions
        .where((t) => t.amountPaisa > 0)
        .fold(0, (s, t) => s + t.amountPaisa);
    final moneyOut = wallet.value?.transactions
        .where((t) => t.amountPaisa < 0)
        .fold(0, (s, t) => s - t.amountPaisa);
    return BrandRefresh(
      onRefresh: () => ref.refresh(walletProvider.future),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(
          AppTheme.gapLg,
          AppTheme.gapSm,
          AppTheme.gapLg,
          AppTheme.gapXl,
        ),
        children: switch (wallet) {
          AsyncData(:final value) => _columns(
            context,
            [
              _BalanceCard(
                balance: value.balancePaisa,
                onTestTopUp: kDebugMode ? () => _testTopUp(context, ref) : null,
                onWithdraw: value.balancePaisa > 0
                    ? () => _withdraw(context, value.balancePaisa)
                    : null,
              ),
              const SizedBox(height: AppTheme.gapLg),
              StatRow(
                children: [
                  StatBox(
                    icon: Icons.south_west_rounded,
                    tone: Tone.success,
                    label: tr('Money in'),
                    value: (moneyIn ?? 0).asRupeesShort,
                  ),
                  StatBox(
                    icon: Icons.north_east_rounded,
                    tone: Tone.neutral,
                    label: tr('Money out'),
                    value: (moneyOut ?? 0).asRupeesShort,
                  ),
                ],
              ),
              // Folded away by default, so the history sits near the top.
              AppCard(
                padding: EdgeInsets.zero,
                child: ExpansionTile(
                  shape: const Border(),
                  collapsedShape: const Border(),
                  leading: const Icon(Icons.verified_user_outlined),
                  title: Text(tr('How your wallet keeps money safe')),
                  childrenPadding: const EdgeInsets.fromLTRB(
                    AppTheme.gapLg,
                    0,
                    AppTheme.gapLg,
                    AppTheme.gapLg,
                  ),
                  children: [
                    NumberedSteps(
                      steps: [
                        (
                          tr('Held, not paid'),
                          tr(
                            'When you hire someone, the price is held here until '
                            'you confirm the work is done.',
                          ),
                        ),
                        (
                          tr('Refunded if it falls through'),
                          tr(
                            'If a job is cancelled before work starts, the money '
                            'comes back to this wallet.',
                          ),
                        ),
                        (
                          tr('Covered for 30 days'),
                          tr(
                            'If the work fails within 30 days, tell us through the '
                            'job and we help put it right.',
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
            [
              if (value.transactions.isEmpty)
                EmptyState(
                  icon: Icons.receipt_long_rounded,
                  title: tr('No transactions yet'),
                  message: tr('Your payments and earnings will appear here.'),
                )
              else ...[
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        tr('History'),
                        style: context.text.titleMedium,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppTheme.gapSm),
                FilterRow(
                  labels: [tr('All'), tr('Money in'), tr('Money out')],
                  selected: _show.index,
                  onSelected: (i) => setState(() => _show = _Show.values[i]),
                ),
                const SizedBox(height: AppTheme.gapMd),
                ..._history(value.transactions),
              ],
            ],
          ),
          AsyncError(:final error) => [
            EmptyState(
              icon: Icons.cloud_off_rounded,
              title: tr("Couldn't load your wallet"),
              message: ApiException.from(error).message,
              action: OutlinedButton(
                onPressed: () => ref.invalidate(walletProvider),
                child: Text(tr('Try again')),
              ),
            ),
          ],
          _ => [const SkeletonCards(count: 2)],
        },
      ),
    );
  }
}

class _BalanceCard extends StatelessWidget {
  const _BalanceCard({
    required this.balance,
    required this.onWithdraw,
    this.onTestTopUp,
  });

  /// Null while there is too little to take out.
  final VoidCallback? onWithdraw;

  final int balance;
  final VoidCallback? onTestTopUp;

  @override
  Widget build(BuildContext context) {
    const onHero = Colors.white;
    return Container(
      padding: const EdgeInsets.all(AppTheme.gapXl),
      decoration: BoxDecoration(
        color: context.palette.heroEnd,
        image: DecorationImage(
          image: const AssetImage(Photos.himalaya),
          fit: BoxFit.cover,
          alignment: const Alignment(0.4, 0.4),
          colorFilter: ColorFilter.mode(
            context.palette.photoTint,
            BlendMode.srcATop,
          ),
        ),
        borderRadius: BorderRadius.circular(AppTheme.radiusLg),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            tr('Available balance'),
            style: context.text.labelMedium!.copyWith(
              color: onHero.withValues(alpha: 0.85),
            ),
          ),
          const SizedBox(height: AppTheme.gapXs),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            // Counts up on arrival and rolls to the new amount after a payment.
            child: CountUp(
              value: balance,
              format: (v) => v.round().asRupees,
              style: context.text.displaySmall!.copyWith(color: onHero),
            ),
          ),
          const SizedBox(height: AppTheme.gapLg),
          // Refunds and unused money can go back to eSewa, Khalti or a bank.
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: onHero,
              // The card's own ink: primary is a pale lavender in dark mode.
              foregroundColor: context.palette.heroMid,
              minimumSize: const Size(0, 44),
            ),
            onPressed: onWithdraw,
            icon: const Icon(Icons.north_east_rounded, size: 18),
            label: Text(tr('Withdraw')),
          ),
          const SizedBox(height: AppTheme.gapSm),
          if (onTestTopUp != null)
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: onHero,
                side: BorderSide(color: onHero.withValues(alpha: 0.5)),
                minimumSize: const Size(0, 44),
              ),
              onPressed: onTestTopUp,
              icon: const Icon(Icons.add_rounded, size: 18),
              label: Text(tr('Add Rs 1,000 test money')),
            )
          else
            Text(
              tr('Top-ups with eSewa and Khalti are coming soon.'),
              style: context.text.bodySmall!.copyWith(
                color: onHero.withValues(alpha: 0.85),
              ),
            ),
        ],
      ),
    );
  }
}

class _TransactionRow extends StatelessWidget {
  const _TransactionRow({required this.item});

  final WalletTransaction item;

  @override
  Widget build(BuildContext context) {
    final incoming = item.amountPaisa > 0;
    final amount = item.amountPaisa.abs().asRupees;
    return Padding(
      padding: const EdgeInsets.all(AppTheme.gapMd + 2),
      child: Row(
        children: [
          IconTile(
            icon: incoming
                ? Icons.south_west_rounded
                : Icons.north_east_rounded,
            tone: incoming ? Tone.success : Tone.neutral,
            size: 42,
          ),
          const SizedBox(width: AppTheme.gapMd),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  tr(
                    transactionLabels[item.transactionType] ??
                        item.transactionType,
                  ),
                  style: context.text.titleSmall,
                ),
                Text(
                  item.createdAt.timeAgo(),
                  style: context.text.bodySmall!.copyWith(
                    color: context.palette.muted,
                  ),
                ),
              ],
            ),
          ),
          Text(
            incoming ? '+$amount' : '-$amount',
            style: context.text.titleSmall!.copyWith(
              fontWeight: FontWeight.w700,
              color: incoming
                  ? context.palette.tone(Tone.success).foreground
                  : context.colors.onSurface,
            ),
          ),
        ],
      ),
    );
  }
}
