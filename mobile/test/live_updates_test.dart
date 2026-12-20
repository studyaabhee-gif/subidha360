import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:subidha360/core/realtime/realtime.dart';
import 'package:subidha360/features/jobs/data/job_repository.dart';
import 'package:subidha360/features/jobs/providers/job_providers.dart';

class MockJobs extends Mock implements JobRepository {}

Future<void> pause(Duration d) => Future<void>.delayed(d);

void main() {
  test(
    'a live notice about a job reloads that job and its lists only',
    () async {
      final repo = MockJobs();
      final live = NoRealtime();
      when(() => repo.bids(any())).thenAnswer((_) async => []);
      when(repo.myJobs).thenAnswer((_) async => []);
      final c = ProviderContainer(
        overrides: [
          realtimeProvider.overrideWithValue(live),
          jobRepositoryProvider.overrideWithValue(repo),
        ],
      );
      addTearDown(c.dispose);
      c.listen(jobBidsProvider('j1'), (_, _) {});
      c.listen(myJobsProvider, (_, _) {});
      await pause(Duration.zero);
      verify(() => repo.bids('j1')).called(1);
      verify(repo.myJobs).called(1);

      // About another job: the list reloads, this job's bids do not.
      live.emit(
        const RealtimeEvent('notify', {'type': 'bid_received', 'job_id': 'j2'}),
      );
      await pause(const Duration(milliseconds: 600));
      verifyNever(() => repo.bids('j1'));
      verify(repo.myJobs).called(1);

      // A burst about this job reloads it once.
      for (var i = 0; i < 3; i++) {
        live.emit(
          const RealtimeEvent('notify', {
            'type': 'bid_received',
            'job_id': 'j1',
          }),
        );
      }
      await pause(const Duration(milliseconds: 600));
      verify(() => repo.bids('j1')).called(1);

      // Other live events, such as chat, change nothing here.
      live.emit(const RealtimeEvent('chat.message', {'job_id': 'j1'}));
      await pause(const Duration(milliseconds: 600));
      verifyNever(() => repo.bids('j1'));
    },
  );
}
