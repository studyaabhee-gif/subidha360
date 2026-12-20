import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:subidha360/core/widgets/schedule_picker.dart';
import 'package:subidha360/features/auth/providers/auth_controller.dart';
import 'package:subidha360/features/jobs/data/job_repository.dart';
import 'package:subidha360/features/jobs/domain/bid.dart';
import 'package:subidha360/features/jobs/domain/calendar.dart';
import 'package:subidha360/features/jobs/domain/job.dart';
import 'package:subidha360/features/jobs/domain/provider_profile.dart';
import 'package:subidha360/features/jobs/presentation/bid_sheet.dart';
import 'package:subidha360/features/jobs/presentation/job_detail_screen.dart';
import 'package:subidha360/features/jobs/providers/job_providers.dart';
import 'package:subidha360/features/provider/data/provider_api.dart';
import 'package:subidha360/features/provider/domain/provider_models.dart';
import 'package:subidha360/features/provider/presentation/calendar_screen.dart';
import 'package:subidha360/features/provider/presentation/earnings_screen.dart';
import 'package:subidha360/features/provider/presentation/quotes_screen.dart';

import 'interaction_test.dart' show FakeAuth, MockJobs, me, openJob, pumpApp;

class MockProviderApi extends Mock implements ProviderApi {}

final _today = DateTime.now();
String _day(int offset) => isoDate(_today.add(Duration(days: offset)));

/// A job the provider 'p' is hired for.
Job _booked(String id, {String? date, String? slot, JobStatus? status}) =>
    openJob().copyWith(
      id: id,
      seekerId: 'c-$id',
      providerId: 'p',
      status: status ?? JobStatus.accepted,
      preferredDate: date,
      preferredSlot: slot,
      escrowAmountPaisa: 50000,
    );

const _tap = QuoteTemplate(
  id: 't1',
  title: 'Tap washer',
  categoryId: 1,
  amountPaisa: 80000,
  partsIncluded: true,
  note: 'Washer included',
);
const _visit = QuoteTemplate(id: 't2', title: 'Visit', amountPaisa: 50000);
const _wiring = QuoteTemplate(
  id: 't3',
  title: 'Socket',
  categoryId: 2,
  amountPaisa: 60000,
);

const _state = MyProviderState(
  id: 'p',
  verified: true,
  checkStatus: CheckStatus.approved,
  checkReason: '',
  availability: null,
  categoryIds: [1],
);

void main() {
  setUpAll(() => registerFallbackValue(_visit));

  group('clashes', () {
    final job = openJob().copyWith(
      id: 'new',
      preferredDate: _day(3),
      preferredSlot: '10-12',
    );

    test('a booked job at the same time clashes', () {
      final work = [_booked('a', date: _day(3), slot: '10-12')];
      expect(bookedAt(work, job)?.id, 'a');
    });

    test('other times, finished jobs and itself do not', () {
      expect(
        bookedAt([_booked('a', date: _day(3), slot: '14-16')], job),
        isNull,
      );
      expect(
        bookedAt([_booked('a', date: _day(4), slot: '10-12')], job),
        isNull,
      );
      expect(
        bookedAt([
          _booked(
            'a',
            date: _day(3),
            slot: '10-12',
            status: JobStatus.completed,
          ),
        ], job),
        isNull,
      );
      expect(bookedAt([job.copyWith(status: JobStatus.accepted)], job), isNull);
    });

    test('jobs wanted as soon as possible never clash', () {
      final soon = openJob().copyWith(id: 'soon');
      expect(bookedAt([_booked('a')], soon), isNull);
      expect(
        bookedAt([_booked('a', date: _day(3), slot: '10-12')], soon),
        isNull,
      );
    });
  });

  test('the calendar shows two weeks and every booked day', () {
    final days = calendarDays(
      [
        _booked('late', date: _day(1), slot: '16-18'),
        _booked('early', date: _day(1), slot: '08-10'),
        _booked('far', date: _day(20), slot: '10-12'),
        _booked('soon'),
      ],
      today: _today,
      iso: isoDate,
      daysOff: {_day(2)},
    );
    expect(days, hasLength(15));
    expect(days.first.date, _day(0));
    expect(days.last.date, _day(20));
    expect([for (final j in days[1].jobs) j.id], ['early', 'late']);
    expect(days[2].off, isTrue);
  });

  test('quotes show for their service or any service', () {
    expect(_tap.suits(1), isTrue);
    expect(_tap.suits(2), isFalse);
    expect(_visit.suits(2), isTrue);
    expect(_visit.toJson().containsKey('category_id'), isFalse);
    expect(_tap.toJson()['category_id'], 1);
  });

  test('statements go back a year from this month', () {
    final months = statementMonths(DateTime(2026, 1, 31));
    expect(months, hasLength(12));
    expect(months.take(3), ['2026-01', '2025-12', '2025-11']);
    expect(statementMonthLabel('2025-11'), 'Nov 2025');
  });

  group('bid sheet', () {
    late MockProviderApi api;
    setUp(() => api = MockProviderApi());

    Future<void> pumpSheet(WidgetTester tester) => pumpApp(
      tester,
      const Scaffold(body: BidSheet(categoryId: 1)),
      overrides: [
        providerApiProvider.overrideWithValue(api),
        quoteTemplatesProvider.overrideWith(
          (_) async => const [_tap, _visit, _wiring],
        ),
      ],
    );

    testWidgets('a saved quote fills the bid in one tap', (tester) async {
      await pumpSheet(tester);
      expect(find.text('Your saved quotes'), findsOneWidget);
      expect(find.textContaining('Tap washer'), findsOneWidget);
      expect(find.textContaining('Visit'), findsOneWidget);
      // A quote for another service is not offered.
      expect(find.textContaining('Socket'), findsNothing);

      await tester.tap(find.textContaining('Tap washer'));
      await tester.pump();
      expect(find.text('800'), findsOneWidget);
      expect(find.text('Washer included'), findsOneWidget);
      final parts = tester.widget<SwitchListTile>(find.byType(SwitchListTile));
      expect(parts.value, isTrue);
      // A used quote is not offered for saving again.
      expect(find.text('Save this price to reuse'), findsNothing);
    });

    testWidgets('a new price can be saved while bidding', (tester) async {
      when(
        () => api.saveQuoteTemplate(any(), id: any(named: 'id')),
      ).thenAnswer((i) async => i.positionalArguments.first as QuoteTemplate);
      await pumpSheet(tester);
      await tester.enterText(find.byType(TextField).first, '1200');
      await tester.tap(find.text('Save this price to reuse'));
      await tester.pump();

      // It needs a name first.
      final send = find.widgetWithText(FilledButton, 'Send bid');
      expect(tester.widget<FilledButton>(send).onPressed, isNull);
      await tester.enterText(
        find.widgetWithText(TextField, 'Name'),
        'Tank clean',
      );
      await tester.pump();
      await tester.ensureVisible(send);
      await tester.tap(send);
      await tester.pumpAndSettle();

      final saved =
          verify(
                () => api.saveQuoteTemplate(captureAny(), id: any(named: 'id')),
              ).captured.single
              as QuoteTemplate;
      expect(saved.title, 'Tank clean');
      expect(saved.amountPaisa, 120000);
      expect(saved.categoryId, 1);
    });
  });

  testWidgets('a provider cannot bid on a job at a time they are booked', (
    tester,
  ) async {
    final jobs = MockJobs();
    when(() => jobs.tracking(any())).thenAnswer((_) async => null);
    when(() => jobs.favorites()).thenAnswer((_) async => const []);
    final job = openJob().copyWith(
      seekerId: 'c',
      preferredDate: _day(2),
      preferredSlot: '10-12',
    );
    await pumpApp(
      tester,
      const JobDetailScreen(jobId: 'j'),
      overrides: [
        authControllerProvider.overrideWith(
          () => FakeAuth(user: me.copyWith(id: 'p')),
        ),
        jobRepositoryProvider.overrideWithValue(jobs),
        jobDetailProvider('j').overrideWith((_) async => job),
        jobBidsProvider('j').overrideWith((_) async => const <Bid>[]),
        assignedJobsProvider.overrideWith(
          (_) async => [_booked('a', date: _day(2), slot: '10-12')],
        ),
        providerDetailProvider('p').overrideWith(
          (_) async =>
              (const PublicProfile(id: 'p', name: 'Ram'), const <Review>[]),
        ),
      ],
    );
    expect(find.text('You are booked at this time'), findsOneWidget);
    final send = find.widgetWithText(FilledButton, 'Send a bid');
    expect(send, findsOneWidget);
    expect(tester.widget<FilledButton>(send).onPressed, isNull);
  });

  testWidgets('the calendar lays out booked days', (tester) async {
    await pumpApp(
      tester,
      const CalendarScreen(),
      overrides: [
        calendarProvider.overrideWith(
          (_) async => [
            _booked('soon'),
            _booked('a', date: _day(0), slot: '10-12'),
          ],
        ),
        myProviderStateProvider.overrideWith(
          (_) async => MyProviderState(
            id: 'p',
            verified: true,
            checkStatus: CheckStatus.approved,
            checkReason: '',
            availability: Availability(weekly: const {}, daysOff: [_day(1)]),
          ),
        ),
      ],
    );
    expect(find.text('As soon as possible'), findsOneWidget);
    expect(find.text('Today'), findsOneWidget);
    expect(find.text('10 AM to 12 PM'), findsOneWidget);
    expect(find.text('Tomorrow'), findsOneWidget);
    expect(find.text('Day off'), findsOneWidget);
    expect(find.text('Free'), findsWidgets);
  });

  group('saved quotes screen', () {
    testWidgets('lists quotes with their price and service', (tester) async {
      await pumpApp(
        tester,
        const QuotesScreen(),
        overrides: [
          quoteTemplatesProvider.overrideWith(
            (_) async => const [_tap, _visit],
          ),
          myProviderStateProvider.overrideWith((_) async => _state),
        ],
      );
      expect(find.text('Tap washer'), findsOneWidget);
      expect(find.text(quoteSummary(_tap)), findsOneWidget);
      expect(find.textContaining('Any service'), findsOneWidget);
      expect(find.text('Add a quote'), findsOneWidget);
    });

    testWidgets('a full list cannot grow', (tester) async {
      await pumpApp(
        tester,
        const QuotesScreen(),
        overrides: [
          quoteTemplatesProvider.overrideWith(
            (_) async => [
              for (var i = 0; i < maxQuoteTemplates; i++)
                QuoteTemplate(id: '$i', title: 'Quote $i', amountPaisa: 100),
            ],
          ),
        ],
      );
      expect(find.text('Add a quote'), findsNothing);
      expect(find.textContaining('the most you can keep'), findsOneWidget);
    });

    testWidgets('an empty list explains itself', (tester) async {
      await pumpApp(
        tester,
        const QuotesScreen(),
        overrides: [quoteTemplatesProvider.overrideWith((_) async => const [])],
      );
      expect(find.text('No saved quotes yet'), findsOneWidget);
    });
  });
}
