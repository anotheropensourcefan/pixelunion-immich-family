import 'package:flutter_test/flutter_test.dart';
import 'package:immich_mobile/domain/models/person.model.dart';
import 'package:immich_mobile/domain/people/person_name_match.dart';

void main() {
  const current = Person(id: 'current', name: '');
  const marie = Person(id: 'marie', name: 'Marie');
  const jose = Person(id: 'jose', name: 'José');
  const otherMarie = Person(id: 'marie-2', name: '  marie  ');

  test('normalizePersonName trims, collapses spaces, ignores case and diacritics', () {
    expect(normalizePersonName('  José   Dupont '), 'jose dupont');
  });

  test('findPeopleWithSameName returns other people with the same normalized name', () {
    final matches = findPeopleWithSameName(
      people: [current, marie, jose, otherMarie],
      name: 'MARIE',
      excludeId: current.id,
    );

    expect(matches.map((person) => person.id), ['marie', 'marie-2']);
  });

  test('findPeopleWithSameName ignores the person being named and empty names', () {
    expect(findPeopleWithSameName(people: [marie], name: 'Marie', excludeId: marie.id), isEmpty);
    expect(findPeopleWithSameName(people: [marie], name: '   ', excludeId: current.id), isEmpty);
  });

  test('findPeopleWithSameName matches names that differ only by accents', () {
    final matches = findPeopleWithSameName(people: [jose], name: 'jose', excludeId: current.id);
    expect(matches, [jose]);
  });
}
