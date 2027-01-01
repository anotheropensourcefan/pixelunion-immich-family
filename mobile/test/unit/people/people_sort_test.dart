import 'package:flutter_test/flutter_test.dart';
import 'package:immich_mobile/domain/models/people_sort.dart';
import 'package:immich_mobile/domain/models/person.model.dart';

void main() {
  final now = DateTime(2027, 1, 10);
  final alice = PersonCollectionItem(
    person: Person(id: 'alice', name: 'Alice', birthDate: DateTime(1990, 1, 12)),
    assetCount: 4,
    newestPhotoAt: DateTime(2026, 12, 1),
  );
  final bob = PersonCollectionItem(
    person: Person(id: 'bob', name: 'Bob', birthDate: DateTime(1988, 3, 2)),
    assetCount: 9,
    newestPhotoAt: DateTime(2026, 6, 1),
  );
  final cara = PersonCollectionItem(
    person: const Person(id: 'cara', name: 'Cara'),
    assetCount: 2,
    newestPhotoAt: DateTime(2027, 1, 1),
  );

  test('sorts next birthday soonest first and keeps people without a birthday last', () {
    const sort = PeopleSort(mode: PeopleSortMode.nextBirthday);

    expect(sort.apply([bob, cara, alice], now: now).map((item) => item.person.id), ['alice', 'bob', 'cara']);
  });

  test('treats a birthday today as the next birthday', () {
    expect(daysUntilNextBirthday(DateTime(1990, 1, 10), now), 0);
    expect(daysUntilNextBirthday(DateTime(1990, 1, 9), now), greaterThan(300));
  });

  test('sorts newest photo and item count', () {
    expect(
      const PeopleSort(mode: PeopleSortMode.newestPhoto).apply([alice, bob, cara]).map((item) => item.person.id),
      ['cara', 'alice', 'bob'],
    );
    expect(
      const PeopleSort(mode: PeopleSortMode.itemCount).apply([alice, bob, cara]).map((item) => item.person.id),
      ['bob', 'alice', 'cara'],
    );
  });

  test('reverses the current people order', () {
    const sort = PeopleSort(mode: PeopleSortMode.itemCount, isReverse: true);

    expect(sort.apply([alice, bob, cara]).map((item) => item.person.id), ['cara', 'alice', 'bob']);
  });
}
