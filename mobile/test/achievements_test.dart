import 'package:flutter_test/flutter_test.dart';
import 'package:subidha360/features/jobs/domain/provider_profile.dart';
import 'package:subidha360/features/jobs/presentation/provider_showcase.dart';

Review _review(List<String> tags) =>
    Review(rating: 5, createdAt: DateTime(2026), tags: tags);

void main() {
  test('a new provider has no badges', () {
    const fresh = PublicProfile(id: 'p', name: 'Sita');
    expect(achievementsFor(fresh, const []), isEmpty);
  });

  test('badges come only from the real record', () {
    const profile = PublicProfile(
      id: 'p',
      name: 'Ram',
      verified: true,
      jobsCompleted: 57,
      rating: 4.9,
      reviewCount: 12,
      yearsExperience: 7,
    );
    final reviews = [
      _review(['On time', 'Polite']),
      _review(['On time']),
      _review(['On time', 'Fair price']),
      _review(['Polite']),
    ];
    final labels = [
      for (final (_, label) in achievementsFor(profile, reviews)) label,
    ];
    expect(labels, [
      'Identity checked',
      '50+ jobs done',
      'Top rated',
      '5+ years',
      'Often praised: On time',
    ]);
  });

  test('a high rating from a handful of reviews is not "top rated"', () {
    const profile = PublicProfile(
      id: 'p',
      name: 'Hari',
      rating: 5,
      reviewCount: 2,
    );
    final labels = achievementsFor(profile, const []).map((a) => a.$2);
    expect(labels, isNot(contains('Top rated')));
  });
}
