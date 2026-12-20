import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:subidha360/core/widgets/schedule_picker.dart';
import 'package:subidha360/features/auth/providers/auth_controller.dart';
import 'package:subidha360/features/jobs/data/job_repository.dart';
import 'package:subidha360/features/jobs/domain/bid.dart';
import 'package:subidha360/features/jobs/domain/job.dart';
import 'package:subidha360/features/jobs/domain/provider_profile.dart';
import 'package:subidha360/features/jobs/domain/repeat_plan.dart';
import 'package:subidha360/features/jobs/presentation/favorites_screen.dart';
import 'package:subidha360/features/jobs/presentation/job_detail_screen.dart';
import 'package:subidha360/features/jobs/presentation/provider_summary.dart';
import 'package:subidha360/features/jobs/presentation/repeat_screens.dart';
import 'package:subidha360/features/jobs/providers/job_providers.dart';
import 'package:subidha360/features/notifications/push.dart';

import 'interaction_test.dart' show FakeAuth, MockJobs, me, pumpApp, startedJob;

RepeatPlan _plan({bool paused = false, String reason = ''}) =>
    RepeatPlan.fromJson({
      'id': 'r',
      'source_job_id': 'j',
      'category_id': 1,
      'every': 'weekly',
      'slot': '10-12',
      'next_date': isoDate(DateTime.now().add(const Duration(days: 9))),
      'address': 'Baneshwor',
      'provider_id': 'p',
      'provider': {'id': 'p', 'name': 'Ram'},
      'paused': paused,
      'paused_reason': reason,
      'last_job_id': 'j2',
      'posted': 1,
    });

void main() {
  setUpAll(() => registerFallbackValue(RepeatEvery.weekly));

  group('provider ranks', () {
    test('read from the profile, and unknown values are ignored', () {
      expect(ProviderRank.parse('top_rated'), ProviderRank.topRated);
      expect(ProviderRank.parse('trusted'), ProviderRank.trusted);
      expect(ProviderRank.parse('new'), ProviderRank.newcomer);
      expect(ProviderRank.parse(null), isNull);
      expect(ProviderRank.parse('legend'), isNull);
    });

    testWidgets('show beside the rating', (tester) async {
      const profile = PublicProfile(
        id: 'p',
        name: 'Ram',
        rank: 'top_rated',
        rating: 4.9,
        reviewCount: 40,
        jobsCompleted: 60,
      );
      await pumpApp(
        tester,
        const Scaffold(body: RatingLabel(profile: profile)),
        overrides: const [],
      );
      expect(find.text('Top rated'), findsOneWidget);
      expect(find.text('4.9'), findsOneWidget);
    });

    testWidgets('a provider with no reviews is simply new', (tester) async {
      await pumpApp(
        tester,
        const Scaffold(
          body: RatingLabel(
            profile: PublicProfile(id: 'p', name: 'Ram', rank: 'new'),
          ),
        ),
        overrides: const [],
      );
      expect(find.text('New on Subidha360'), findsOneWidget);
      expect(find.byType(RankTag), findsNothing);
    });
  });

  test('growth notices open the right screen', () {
    expect(pushRoute({'type': 'provider.free'}), '/favorites');
    expect(pushRoute({'type': 'repeat.paused'}), '/repeats');
    expect(pushRoute({'type': 'repeat.posted', 'job_id': 'j'}), '/jobs/j');
  });

  group('saved provider free', () {
    late MockJobs jobs;
    setUp(() => jobs = MockJobs());

    Future<void> pumpLine(WidgetTester tester, SavedStatus status) =>
        pumpApp(
          tester,
          const Scaffold(body: SavedStateLine(providerId: 'p')),
          overrides: [
            jobRepositoryProvider.overrideWithValue(jobs),
            savedStatusesProvider.overrideWith((_) async => {'p': status}),
          ],
        );

    testWidgets('a busy provider can be watched', (tester) async {
      when(() => jobs.watchProvider('p')).thenAnswer((_) async {});
      await pumpLine(
        tester,
        const SavedStatus(providerId: 'p', state: SavedState.busy),
      );
      expect(find.text('On a job right now'), findsOneWidget);
      await tester.tap(find.text('Tell me when free'));
      await tester.pumpAndSettle();
      verify(() => jobs.watchProvider('p')).called(1);
      expect(find.textContaining("when they're free"), findsOneWidget);
    });

    testWidgets('watching can be turned off', (tester) async {
      when(() => jobs.unwatchProvider('p')).thenAnswer((_) async {});
      await pumpLine(
        tester,
        const SavedStatus(
          providerId: 'p',
          state: SavedState.away,
          watching: true,
        ),
      );
      expect(find.text('Not taking jobs right now'), findsOneWidget);
      await tester.tap(find.text("We'll tell you"));
      await tester.pumpAndSettle();
      verify(() => jobs.unwatchProvider('p')).called(1);
    });

    testWidgets('a free provider needs no bell', (tester) async {
      await pumpLine(
        tester,
        const SavedStatus(providerId: 'p', state: SavedState.free),
      );
      expect(find.text('Free now'), findsOneWidget);
      expect(find.byType(TextButton), findsNothing);
    });
  });

  group('regular bookings', () {
    late MockJobs jobs;
    setUp(() => jobs = MockJobs());

    final done = startedJob().copyWith(
      status: JobStatus.completed,
      completedAt: DateTime.now(),
      preferredSlot: '14-16',
    );

    Future<void> pumpDetail(WidgetTester tester, RepeatPlan? plan) async {
      when(() => jobs.tracking(any())).thenAnswer((_) async => null);
      when(() => jobs.favorites()).thenAnswer((_) async => const []);
      when(() => jobs.repeatFromJob('j')).thenAnswer((_) async => plan);
      await pumpApp(
        tester,
        const JobDetailScreen(jobId: 'j'),
        overrides: [
          authControllerProvider.overrideWith(() => FakeAuth(user: me)),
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

    testWidgets('start from a finished job', (tester) async {
      when(
        () => jobs.createRepeat(
          'j',
          every: any(named: 'every'),
          firstDate: any(named: 'firstDate'),
          slot: any(named: 'slot'),
        ),
      ).thenAnswer((_) async => _plan());
      await pumpDetail(tester, null);

      await tester.scrollUntilVisible(find.text('Book this regularly'), 200);
      // Past the bar at the bottom of the screen.
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -300));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Book this regularly'));
      await tester.pumpAndSettle();
      expect(find.textContaining('nothing is paid without you'), findsOne);

      await tester.tap(find.text('Every 2 weeks'));
      await tester.pumpAndSettle();
      final start = find.text('Start regular booking');
      await tester.ensureVisible(start);
      await tester.tap(start);
      await tester.pumpAndSettle();

      final week = isoDate(DateTime.now().add(const Duration(days: 7)));
      verify(
        () => jobs.createRepeat(
          'j',
          every: RepeatEvery.fortnightly,
          firstDate: week,
          // The time the last job was done keeps its place.
          slot: '14-16',
        ),
      ).called(1);
    });

    testWidgets('a job that repeats says so', (tester) async {
      await pumpDetail(tester, _plan());
      await tester.scrollUntilVisible(find.text('Manage'), 200);
      expect(find.textContaining('Repeats: Every week'), findsOneWidget);
      expect(find.text('Book this regularly'), findsNothing);
    });

    Future<void> pumpList(WidgetTester tester, List<RepeatPlan> plans) =>
        pumpApp(
          tester,
          const RepeatsScreen(),
          overrides: [
            jobRepositoryProvider.overrideWithValue(jobs),
            repeatsProvider.overrideWith((_) async => plans),
          ],
        );

    testWidgets('the list skips, pauses and stops', (tester) async {
      when(() => jobs.skipRepeat('r')).thenAnswer((_) async => _plan());
      when(
        () => jobs.pauseRepeat('r', paused: true),
      ).thenAnswer((_) async => _plan(paused: true));
      when(() => jobs.deleteRepeat('r')).thenAnswer((_) async {});
      await pumpList(tester, [_plan()]);

      expect(find.text('Ram is asked first'), findsOneWidget);
      expect(find.textContaining('Every week'), findsOneWidget);

      await tester.tap(find.text('Skip next visit'));
      await tester.pumpAndSettle();
      verify(() => jobs.skipRepeat('r')).called(1);

      await tester.tap(find.text('Pause'));
      await tester.pumpAndSettle();
      verify(() => jobs.pauseRepeat('r', paused: true)).called(1);

      await tester.tap(find.text('Stop'));
      await tester.pumpAndSettle();
      expect(find.text('Stop this regular booking?'), findsOneWidget);
      await tester.tap(find.widgetWithText(FilledButton, 'Stop'));
      await tester.pumpAndSettle();
      verify(() => jobs.deleteRepeat('r')).called(1);
    });

    testWidgets('a plan paused by us says why', (tester) async {
      await pumpList(tester, [
        _plan(paused: true, reason: 'this service is not offered any more'),
      ]);
      expect(find.text('Paused'), findsOneWidget);
      expect(find.text("We couldn't post the last visit"), findsOneWidget);
      expect(find.text('Restart'), findsOneWidget);
      expect(find.text('Skip next visit'), findsNothing);
    });

    testWidgets('an empty list says how to start', (tester) async {
      await pumpList(tester, const []);
      expect(find.text('No regular bookings yet'), findsOneWidget);
    });
  });
}
