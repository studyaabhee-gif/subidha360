import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:subidha360/core/providers/core_providers.dart';
import 'package:subidha360/core/theme/app_theme.dart';
import 'package:subidha360/features/wallet/data/wallet_repository.dart';
import 'package:subidha360/features/wallet/domain/wallet.dart';
import 'package:subidha360/features/wallet/presentation/add_money_sheet.dart';
import 'package:subidha360/features/wallet/presentation/wallet_tab.dart';

import 'support/memory_token_storage.dart';

class MockWallet extends Mock implements WalletRepository {}

const _options = TopUpOptions(
  methods: ['esewa', 'khalti'],
  minPaisa: 1000,
  maxPaisa: 10000000,
);

TopUp _topUp(String status, {String method = 'esewa'}) =>
    TopUp(id: 't1', method: method, amountPaisa: 200000, status: status);

Future<void> _pump(WidgetTester tester, Widget child, MockWallet repo) async {
  tester.view.physicalSize = const Size(412, 880) * 2;
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        tokenStorageProvider.overrideWithValue(MemoryTokenStorage()),
        walletRepositoryProvider.overrideWithValue(repo),
        walletProvider.overrideWith(
          (_) async => const Wallet(balancePaisa: 0, transactions: []),
        ),
      ],
      child: MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(body: child),
      ),
    ),
  );
  for (var i = 0; i < 5; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  setUpAll(() => registerFallbackValue(0));

  testWidgets('the sheet checks the amount and starts the chosen payment', (
    tester,
  ) async {
    final repo = MockWallet();
    when(repo.topUpOptions).thenAnswer((_) async => _options);
    when(() => repo.beginTopUp(any(), any())).thenAnswer(
      (_) async => (
        _topUp('pending', method: 'khalti'),
        Uri.parse('http://api/v1/pay/t1'),
      ),
    );
    Object? popped;
    await _pump(
      tester,
      Builder(
        builder: (context) => TextButton(
          onPressed: () async {
            popped = await showModalBottomSheet<Object>(
              context: context,
              isScrollControlled: true,
              builder: (_) => const AddMoneySheet(),
            );
          },
          child: const Text('open'),
        ),
      ),
      repo,
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    // Too little is refused before anything is sent.
    await tester.enterText(find.byType(TextFormField), '5');
    await tester.tap(find.text('Continue to eSewa'));
    await tester.pump();
    expect(find.textContaining('Add between'), findsOneWidget);
    verifyNever(() => repo.beginTopUp(any(), any()));

    // A quick amount, then Khalti.
    await tester.tap(find.byType(ChoiceChip).at(2));
    await tester.tap(find.text('Khalti'));
    await tester.pump();
    await tester.tap(find.text('Continue to Khalti'));
    await tester.pumpAndSettle();

    verify(() => repo.beginTopUp('khalti', 200000)).called(1);
    expect(popped, isA<(TopUp, Uri)>());
  });

  testWidgets('coming back from a paid top-up says the money arrived', (
    tester,
  ) async {
    final repo = MockWallet();
    final answers = [_topUp('pending'), _topUp('paid')];
    when(() => repo.topUp('t1')).thenAnswer((_) async => answers.removeAt(0));
    await _pump(tester, const WalletTab(topUpId: 't1'), repo);
    expect(find.textContaining('added to your wallet'), findsNothing);

    // Still pending at first; asked again a few seconds later.
    await tester.pump(const Duration(seconds: 3));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.textContaining('added to your wallet'), findsOneWidget);
    verify(() => repo.topUp('t1')).called(2);
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('a failed top-up says no money was taken', (tester) async {
    final repo = MockWallet();
    when(() => repo.topUp('t1')).thenAnswer((_) async => _topUp('failed'));
    await _pump(tester, const WalletTab(topUpId: 't1'), repo);
    expect(find.textContaining('No money was taken'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
    verify(() => repo.topUp('t1')).called(1);
  });
}
