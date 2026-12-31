import 'package:diacritic/diacritic.dart';
import 'package:immich_mobile/domain/models/person.model.dart';

/// Normalize a person name for duplicate detection.
///
/// Trims, collapses internal whitespace, lowercases, and strips diacritics so
/// ` José ` and `jose` are treated as the same name.
String normalizePersonName(String name) {
  return removeDiacritics(name.trim().replaceAll(RegExp(r'\s+'), ' ')).toLowerCase();
}

/// Other visible people whose name matches [name] after [normalizePersonName].
List<Person> findPeopleWithSameName({required List<Person> people, required String name, required String excludeId}) {
  final needle = normalizePersonName(name);
  if (needle.isEmpty) {
    return const [];
  }

  return [
    for (final person in people)
      if (person.id != excludeId && normalizePersonName(person.name) == needle) person,
  ];
}
