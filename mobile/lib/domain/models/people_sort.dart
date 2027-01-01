import 'package:immich_mobile/constants/enums.dart';
import 'package:immich_mobile/domain/models/person.model.dart';
import 'package:immich_mobile/generated/translations.g.dart';

enum PeopleSortMode {
  nextBirthday,
  newestPhoto,
  itemCount;

  SortOrder get defaultOrder => switch (this) {
    PeopleSortMode.nextBirthday => SortOrder.asc,
    PeopleSortMode.newestPhoto => SortOrder.desc,
    PeopleSortMode.itemCount => SortOrder.desc,
  };

  String label(Translations t) => switch (this) {
    PeopleSortMode.nextBirthday => t.people_sort_birthday,
    PeopleSortMode.newestPhoto => t.local_album_sort_newest,
    PeopleSortMode.itemCount => t.local_album_sort_count,
  };

  SortOrder effectiveOrder(bool isReverse) => isReverse ? defaultOrder.reverse() : defaultOrder;
}

class PersonCollectionItem {
  final Person person;
  final int assetCount;
  final DateTime? newestPhotoAt;

  const PersonCollectionItem({required this.person, required this.assetCount, this.newestPhotoAt});
}

class PeopleSort {
  final PeopleSortMode mode;
  final bool isReverse;

  const PeopleSort({this.mode = PeopleSortMode.itemCount, this.isReverse = false});

  List<PersonCollectionItem> apply(List<PersonCollectionItem> people, {DateTime? now}) {
    final sorted = [...people]..sort((a, b) => _compare(a, b, now ?? DateTime.now()));
    if (isReverse) {
      return sorted.reversed.toList();
    }
    return sorted;
  }

  int _compare(PersonCollectionItem a, PersonCollectionItem b, DateTime now) {
    final primary = switch (mode) {
      PeopleSortMode.nextBirthday => _compareBirthday(a.person.birthDate, b.person.birthDate, now),
      PeopleSortMode.newestPhoto => _compareDateDesc(a.newestPhotoAt, b.newestPhotoAt),
      PeopleSortMode.itemCount => b.assetCount.compareTo(a.assetCount),
    };
    if (primary != 0) {
      return primary;
    }
    return a.person.name.toLowerCase().compareTo(b.person.name.toLowerCase());
  }
}

int daysUntilNextBirthday(DateTime birthDate, DateTime now) {
  final today = DateTime(now.year, now.month, now.day);
  var next = _birthdayInYear(birthDate, today.year);
  if (next.isBefore(today)) {
    next = _birthdayInYear(birthDate, today.year + 1);
  }
  return next.difference(today).inDays;
}

DateTime _birthdayInYear(DateTime birthDate, int year) {
  final lastDay = DateTime(year, birthDate.month + 1, 0).day;
  final day = birthDate.day > lastDay ? lastDay : birthDate.day;
  return DateTime(year, birthDate.month, day);
}

int _compareBirthday(DateTime? a, DateTime? b, DateTime now) {
  if (a == null && b == null) {
    return 0;
  }
  if (a == null) {
    return 1;
  }
  if (b == null) {
    return -1;
  }
  return daysUntilNextBirthday(a, now).compareTo(daysUntilNextBirthday(b, now));
}

int _compareDateDesc(DateTime? a, DateTime? b) {
  if (a == null && b == null) {
    return 0;
  }
  if (a == null) {
    return 1;
  }
  if (b == null) {
    return -1;
  }
  return b.compareTo(a);
}
