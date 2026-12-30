import 'package:flutter_test/flutter_test.dart';
import 'package:immich_mobile/domain/models/asset/base_asset.model.dart';
import 'package:immich_mobile/domain/models/person.model.dart';
import 'package:immich_mobile/models/search/search_filter.model.dart';

import '../factories/remote_album_factory.dart';

SearchFilter emptyFilter({
  Set<Person> people = const {},
  SearchDisplayFilters display = const SearchDisplayFilters(isNotInAlbum: false, isArchive: false, isFavorite: false),
}) {
  return SearchFilter(
    people: people,
    location: const SearchLocationFilter(),
    camera: const SearchCameraFilter(),
    date: const SearchDateFilter(),
    display: display,
    rating: const SearchRatingFilter(),
    mediaType: AssetType.other,
  );
}

void main() {
  test('is empty when no filters are set', () {
    expect(emptyFilter().isEmpty, isTrue);
  });

  test('is not empty when an album is selected', () {
    final filter = emptyFilter().copyWith(albums: {RemoteAlbumFactory.create(name: 'Vacances')});
    expect(filter.isEmpty, isFalse);
  });

  test('stays active when albums, favorites, and people are combined', () {
    final filter =
        emptyFilter(
          people: {const Person(id: 'person-1', name: 'Mamie')},
          display: const SearchDisplayFilters(isNotInAlbum: false, isArchive: false, isFavorite: true),
        ).copyWith(
          albums: {
            RemoteAlbumFactory.create(id: 'album-1', name: 'Vacances'),
            RemoteAlbumFactory.create(id: 'album-2', name: 'Famille'),
          },
        );

    expect(filter.isEmpty, isFalse);
    expect(filter.albums, hasLength(2));
    expect(filter.people, hasLength(1));
    expect(filter.display.isFavorite, isTrue);
  });
}
