import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:subidha360/features/auth/providers/auth_controller.dart';
import 'package:subidha360/features/jobs/data/job_repository.dart';
import 'package:subidha360/features/jobs/domain/bid.dart';
import 'package:subidha360/features/jobs/domain/customer_rating.dart';
import 'package:subidha360/features/jobs/domain/job.dart';
import 'package:subidha360/features/jobs/domain/provider_profile.dart';
import 'package:subidha360/features/jobs/presentation/job_detail_screen.dart';
import 'package:subidha360/features/jobs/presentation/provider_showcase.dart';
import 'package:subidha360/features/jobs/providers/job_providers.dart';
import 'package:subidha360/features/notifications/push.dart';
import 'package:subidha360/features/provider/domain/provider_models.dart';
import 'package:subidha360/features/provider/presentation/selfie_card.dart';

import 'interaction_test.dart' show FakeAuth, MockJobs, me, pumpApp, startedJob;

MyProviderState _state(Map<String, dynamic> extra) => MyProviderState.fromJson({
  'id': 'p',
  'is_verified': true,
  'verification': {'status': 'APPROVED'},
  ...extra,
});

void main() {
  setUpAll(() => registerFallbackValue(const CustomerRating(rating: 1)));

  group('police report', () {
    test('the badge lasts until the date the server gives', () {
      final soon = DateTime.now().add(const Duration(days: 10));
      final later = DateTime.now().add(const Duration(days: 200));
      final past = DateTime.now().subtract(const Duration(days: 1));
      PoliceStatus police(DateTime until, [String status = 'APPROVED']) =>
          _state({
            'police_check': {
              'status': status,
              'valid_until': until.toUtc().toIso8601String(),
            },
          }).police;

      expect(police(later).valid, isTrue);
      expect(police(later).endingSoon, isFalse);
      expect(police(soon).endingSoon, isTrue);
      expect(police(past).expired, isTrue);
      expect(police(past).valid, isFalse);
      // A renewal waiting for a decision keeps the earlier approval.
      expect(police(later, 'PENDING').valid, isTrue);
      expect(_state({}).police.status, isEmpty);
    });

    test('customers see a Police checked badge only when it is current', () {
      final profile = PublicProfile.fromJson({
        'id': 'p',
        'name': 'Ram',
        'verified': true,
        'police_checked': true,
      });
      expect(profile.policeChecked, isTrue);
      final labels = [
        for (final (_, label) in achievementsFor(profile, const [])) label,
      ];
      expect(labels, ['Identity checked', 'Police checked']);
      expect(
        achievementsFor(profile.copyWith(policeChecked: false), const []),
        hasLength(1),
      );
    });
  });

  group('selfie check', () {
    test('reads what the server asks for', () {
      final asked = _state({
        'selfie_check': {'status': 'ASKED', 'due_by': '2026-12-25T00:00:00Z'},
      }).selfie;
      expect(asked.needed, isTrue);
      expect(asked.dueBy, DateTime.utc(2026, 12, 25));

      final paused = _state({
        'is_verified': false,
        'selfie_check': {'status': 'PENDING', 'paused': true},
      }).selfie;
      expect(paused.needed, isFalse);
      expect(paused.showing, isTrue);

      expect(
        _state({
          'selfie_check': {'status': ''},
        }).selfie.showing,
        isFalse,
      );
    });

    testWidgets('asks for the selfie with a camera button', (tester) async {
      await pumpApp(
        tester,
        Scaffold(
          body: SelfieCard(
            state: _state({
              'selfie_check': {'status': 'ASKED'},
            }),
          ),
        ),
        overrides: const [],
      );
      expect(find.text('Time for a quick selfie'), findsOneWidget);
      expect(find.text('Take the selfie'), findsOneWidget);
    });

    testWidgets('a paused badge says why and how to get it back', (
      tester,
    ) async {
      await pumpApp(
        tester,
        Scaffold(
          body: SelfieCard(
            state: _state({
              'is_verified': false,
              'selfie_check': {
                'status': 'REJECTED',
                'reason': 'The photo is blurred or too dark.',
                'paused': true,
              },
            }),
          ),
        ),
        overrides: const [],
      );
      expect(find.text('Selfie not accepted'), findsOneWidget);
      expect(find.textContaining('blurred'), findsOneWidget);
      expect(find.text('Take a new selfie'), findsOneWidget);
    });

    testWidgets('nothing shows when no check is under way', (tester) async {
      await pumpApp(
        tester,
        Scaffold(body: SelfieCard(state: _state({}))),
        overrides: const [],
      );
      expect(find.byType(FilledButton), findsNothing);
      expect(find.byType(Text), findsNothing);
    });
  });

  test('check notices open the identity check screen', () {
    for (final type in checkNotices) {
      expect(pushRoute({'type': type}), '/provider/verify');
    }
    expect(pushRoute({'type': 'job.completed', 'job_id': 'j'}), '/jobs/j');
  });

  group('rating the customer', () {
    late MockJobs jobs;
    setUp(() => jobs = MockJobs());

    final done = startedJob().copyWith(
      status: JobStatus.completed,
      completedAt: DateTime.now(),
    );

    Future<void> pumpDetail(WidgetTester tester, String as) async {
      when(() => jobs.tracking(any())).thenAnswer((_) async => null);
      when(() => jobs.favorites()).thenAnswer((_) async => const []);
      await pumpApp(
        tester,
        const JobDetailScreen(jobId: 'j'),
        overrides: [
          authControllerProvider.overrideWith(
            () => FakeAuth(user: me.copyWith(id: as)),
          ),
          jobRepositoryProvider.overrideWithValue(jobs),
          jobDetailProvider('j').overrideWith((_) async => done),
          jobBidsProvider('j').overrideWith((_) async => const <Bid>[]),
          providerDetailProvider('p').overrideWith(
            (_) async =>
                (const PublicProfile(id: 'p', name: 'Ram'), const <Review>[]),
          ),
        ],
      );
    }

    testWidgets('the provider rates privately, with problems in order', (
      tester,
    ) async {
      when(() => jobs.customerRating('j')).thenAnswer((_) async => null);
      when(() => jobs.rateCustomer('j', any())).thenAnswer((_) async {});
      await pumpDetail(tester, 'p');

      await tester.scrollUntilVisible(find.text('Rate this customer'), 200);
      await tester.tap(find.text('Rate this customer'));
      await tester.pumpAndSettle();
      expect(find.textContaining('The customer never sees this'), findsOne);

      // Nothing to save until a star is chosen.
      final save = find.widgetWithText(FilledButton, 'Save rating');
      expect(tester.widget<FilledButton>(save).onPressed, isNull);

      await tester.tap(find.byTooltip('2 out of 5'));
      await tester.tap(find.text('Felt unsafe'));
      await tester.tap(find.text('Not home at the agreed time'));
      await tester.pumpAndSettle();
      expect(find.textContaining('call the police on 100'), findsOneWidget);

      await tester.ensureVisible(save);
      await tester.tap(save);
      await tester.pumpAndSettle();
      final sent =
          verify(() => jobs.rateCustomer('j', captureAny())).captured.single
              as CustomerRating;
      expect(sent.rating, 2);
      expect(sent.tags, ['no_show', 'unsafe']);
    });

    testWidgets('a rated customer is not offered again', (tester) async {
      when(() => jobs.customerRating('j'))
          .thenAnswer((_) async => const CustomerRating(rating: 5));
      await pumpDetail(tester, 'p');
      expect(find.text('Rate this customer'), findsNothing);
    });

    testWidgets('the customer never sees the option', (tester) async {
      await pumpDetail(tester, 'me');
      expect(find.text('Rate this customer'), findsNothing);
      verifyNever(() => jobs.customerRating(any()));
    });
  });
}
