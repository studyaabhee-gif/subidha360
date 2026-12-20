import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/realtime/realtime.dart';
import '../domain/wallet.dart';

part 'wallet_repository.g.dart';

@Riverpod(keepAlive: true)
WalletRepository walletRepository(Ref ref) =>
    WalletRepository(ref.watch(dioProvider));

/// Reloads when a notification arrives, since refunds, payouts and payments
/// all come with one.
@riverpod
Future<Wallet> wallet(Ref ref) {
  reloadOnLive(ref, isNotice);
  return ref.watch(walletRepositoryProvider).wallet();
}

class WalletRepository {
  const WalletRepository(this._dio);

  final Dio _dio;

  Future<Wallet> wallet() => apiCall(() async {
    final response = await _dio.get<Map<String, dynamic>>('/v1/wallet');
    return Wallet.fromJson(response.data!);
  });

  /// The smallest withdrawal, what is left under the cap, and what is
  /// still on its way.
  Future<WithdrawalLimits> withdrawals() => apiCall(() async {
    final response = await _dio.get<Map<String, dynamic>>('/v1/me/withdrawals');
    return WithdrawalLimits.fromJson(response.data!);
  });

  /// The payment services that can add money, and the limits on one top-up.
  Future<TopUpOptions> topUpOptions() => apiCall(() async {
    final response = await _dio.get<Map<String, dynamic>>(
      '/v1/wallet/top-ups/methods',
    );
    return TopUpOptions.fromJson(response.data!);
  });

  /// Starts adding money. Returns the top-up and the page to pay on.
  Future<(TopUp, Uri)> beginTopUp(String method, int amountPaisa) =>
      apiCall(() async {
        final response = await _dio.post<Map<String, dynamic>>(
          '/v1/wallet/top-ups',
          data: {
            'method': method,
            'amount_paisa': amountPaisa,
            'client': kIsWeb ? 'web' : 'app',
          },
        );
        return (
          TopUp.fromJson(response.data!['top_up'] as Map<String, dynamic>),
          Uri.parse(response.data!['pay_url'] as String),
        );
      });

  /// One top-up. The server asks the gateway again if it is still pending.
  Future<TopUp> topUp(String id) => apiCall(() async {
    final response = await _dio.get<Map<String, dynamic>>(
      '/v1/wallet/top-ups/$id',
    );
    return TopUp.fromJson(response.data!);
  });

  /// Development only. The server rejects this outside development mode.
  Future<void> devTopUp(int amountPaisa) => apiCall(() async {
    await _dio.post<void>(
      '/v1/dev/wallet/top-up',
      data: {'amount_paisa': amountPaisa},
    );
  });
}

/// What someone may withdraw now.
class WithdrawalLimits {
  const WithdrawalLimits({
    required this.minPaisa,
    required this.leftPaisa,
    required this.onTheWayPaisa,
  });

  factory WithdrawalLimits.fromJson(Map<String, dynamic> j) => WithdrawalLimits(
    minPaisa: (j['min_paisa'] as num?)?.toInt() ?? 10000,
    leftPaisa: (j['left_paisa'] as num?)?.toInt(),
    onTheWayPaisa: [
      for (final w in (j['items'] as List?) ?? const [])
        if ((w as Map)['status'] == 'PENDING')
          (w['amount_paisa'] as num).toInt(),
    ].fold(0, (a, b) => a + b),
  );

  final int minPaisa;

  /// Left under the 30-day cap for people without an identity check; null
  /// for those with one.
  final int? leftPaisa;

  /// Asked for and not yet sent.
  final int onTheWayPaisa;
}

/// The signed-in person's withdrawal limits.
final withdrawalLimitsProvider = FutureProvider.autoDispose<WithdrawalLimits>(
  (ref) => ref.watch(walletRepositoryProvider).withdrawals(),
);

/// How money can be added.
class TopUpOptions {
  const TopUpOptions({
    required this.methods,
    required this.minPaisa,
    required this.maxPaisa,
  });

  factory TopUpOptions.fromJson(Map<String, dynamic> j) => TopUpOptions(
    methods: [for (final m in (j['methods'] as List?) ?? const []) m as String],
    minPaisa: (j['min_paisa'] as num?)?.toInt() ?? 1000,
    maxPaisa: (j['max_paisa'] as num?)?.toInt() ?? 10000000,
  );

  /// Gateway names, such as esewa and khalti, in the order to offer them.
  final List<String> methods;
  final int minPaisa;
  final int maxPaisa;
}

/// One attempt to add money through eSewa or Khalti.
class TopUp {
  const TopUp({
    required this.id,
    required this.method,
    required this.amountPaisa,
    required this.status,
  });

  factory TopUp.fromJson(Map<String, dynamic> j) => TopUp(
    id: j['id'] as String,
    method: j['method'] as String,
    amountPaisa: (j['amount_paisa'] as num).toInt(),
    status: j['status'] as String,
  );

  final String id;
  final String method;
  final int amountPaisa;

  /// pending, paid or failed.
  final String status;

  bool get isPaid => status == 'paid';
  bool get isFailed => status == 'failed';
}

/// What the wallet can add money through.
final topUpOptionsProvider = FutureProvider.autoDispose<TopUpOptions>(
  (ref) => ref.watch(walletRepositoryProvider).topUpOptions(),
);

/// The display name of a payment service.
String gatewayName(String method) => switch (method) {
  'esewa' => 'eSewa',
  'khalti' => 'Khalti',
  _ => method,
};
