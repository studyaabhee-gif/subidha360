import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/providers/core_providers.dart';
import '../domain/wallet.dart';

part 'wallet_repository.g.dart';

@Riverpod(keepAlive: true)
WalletRepository walletRepository(Ref ref) =>
    WalletRepository(ref.watch(dioProvider));

@riverpod
Future<Wallet> wallet(Ref ref) => ref.watch(walletRepositoryProvider).wallet();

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
