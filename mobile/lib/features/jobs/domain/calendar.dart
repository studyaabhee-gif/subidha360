import 'job.dart';

/// Whether a job holds a provider's time.
bool holdsTime(Job job) =>
    job.status == JobStatus.accepted || job.status == JobStatus.inProgress;

/// The provider's own job at the same date and time window as [job], if any.
/// Jobs wanted as soon as possible have no time, so they never clash. The
/// server refuses a clashing bid anyway; this lets the app say so first.
Job? bookedAt(Iterable<Job> work, Job job) {
  final date = job.preferredDate;
  final slot = job.preferredSlot;
  if (date == null || date.isEmpty || slot == null || slot.isEmpty) {
    return null;
  }
  for (final other in work) {
    if (other.id != job.id &&
        holdsTime(other) &&
        other.preferredDate == date &&
        other.preferredSlot == slot) {
      return other;
    }
  }
  return null;
}

/// One day of a provider's calendar.
class CalendarDay {
  const CalendarDay({required this.date, required this.jobs, this.off = false});

  /// YYYY-MM-DD.
  final String date;
  final List<Job> jobs;

  /// A day the provider marked as a day off.
  final bool off;
}

/// Lays booked jobs out over [days] days from [today], time window order
/// within a day. Jobs dated outside the range still get their own day, so
/// nothing booked is hidden.
List<CalendarDay> calendarDays(
  List<Job> booked, {
  required DateTime today,
  int days = 14,
  Set<String> daysOff = const {},
  required String Function(DateTime) iso,
}) {
  final byDate = <String, List<Job>>{};
  for (final job in booked) {
    final date = job.preferredDate;
    if (date == null || date.isEmpty) continue;
    byDate.putIfAbsent(date, () => []).add(job);
  }
  final dates = {
    for (var i = 0; i < days; i++)
      iso(DateTime(today.year, today.month, today.day + i)),
    ...byDate.keys,
  }.toList()..sort();
  return [
    for (final date in dates)
      CalendarDay(
        date: date,
        jobs: (byDate[date] ?? [])
          ..sort(
            (a, b) => (a.preferredSlot ?? '').compareTo(b.preferredSlot ?? ''),
          ),
        off: daysOff.contains(date),
      ),
  ];
}
