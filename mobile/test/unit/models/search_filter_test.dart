import 'package:flutter_test/flutter_test.dart';
import 'package:immich_mobile/domain/models/album/album.model.dart';
import 'package:immich_mobile/domain/models/asset/base_asset.model.dart';
import 'package:immich_mobile/domain/models/person.model.dart';
import 'package:immich_mobile/models/search/search_filter.model.dart';
import 'package:immich_mobile/utils/option.dart';

import '../factories/remote_album_factory.dart';

SearchFilter emptyFilter({
  Set<SearchPersonSelection> people = const {},
  SearchDisplayFilters display = const SearchDisplayFilters(),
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
    final filter = emptyFilter().copyWith(
      albums: {SearchAlbumSelection(album: RemoteAlbumFactory.create(name: 'Vacances'))},
    );
    expect(filter.isEmpty, isFalse);
  });

  test('stays active when albums, favorites, and people are combined', () {
    final filter =
        emptyFilter(
          people: {
            const SearchPersonSelection(
              person: Person(id: 'person-1', name: 'Mamie'),
            ),
          },
          display: const SearchDisplayFilters(favorite: SearchDisplayMode.include),
        ).copyWith(
          albums: {
            SearchAlbumSelection(
              album: RemoteAlbumFactory.create(id: 'album-1', name: 'Vacances'),
            ),
            SearchAlbumSelection(
              album: RemoteAlbumFactory.create(id: 'album-2', name: 'Famille'),
            ),
          },
        );

    expect(filter.isEmpty, isFalse);
    expect(filter.albums, hasLength(2));
    expect(filter.people, hasLength(1));
    expect(filter.display.isFavorite, isTrue);
  });

  test('is not empty when a person is excluded', () {
    final filter = emptyFilter(
      people: {
        const SearchPersonSelection(
          person: Person(id: 'person-1', name: 'Papa'),
          mode: SearchMatchMode.exclude,
        ),
      },
    );
    expect(filter.isEmpty, isFalse);
    expect(filter.requiresStructuredFilter, isTrue);
  });

  test('is not empty for only this person and photos with no person', () {
    expect(emptyFilter().copyWith(onlyThisPerson: true).isEmpty, isFalse);
    expect(emptyFilter().copyWith(noPeople: true).isEmpty, isFalse);
    expect(emptyFilter().copyWith(noPeople: true).requiresStructuredFilter, isTrue);
  });

  test('is not empty for shared with and I am, including with other filters', () {
    final sharedWithMe = emptyFilter().copyWith(sharedWithMe: true);
    expect(sharedWithMe.isEmpty, isFalse);
    expect(sharedWithMe.isAlbumAccessOnly, isTrue);
    expect(sharedWithMe.requiresStructuredFilter, isTrue);

    final combined = emptyFilter(
      people: {
        const SearchPersonSelection(
          person: Person(id: 'person-1', name: 'Mamie'),
        ),
      },
    ).copyWith(sharedWithUserId: 'user-2', sharedWithUserName: 'Papa', iAmRole: AlbumUserRole.viewer);

    expect(combined.isEmpty, isFalse);
    expect(combined.isAlbumAccessOnly, isFalse);
    expect(combined.hasAlbumAccessFilter, isTrue);
  });

  test('star rating compares and favorites live on the rating filter', () {
    final filter = emptyFilter().copyWith(
      rating: const SearchRatingFilter(
        rating: Option.some(3),
        compares: {SearchRatingCompare.equal, SearchRatingCompare.greater},
        favorite: SearchDisplayMode.include,
      ),
    );

    expect(filter.isEmpty, isFalse);
    expect(filter.rating.isRatingSet, isTrue);
    expect(filter.favoriteFilter, SearchDisplayMode.include);
    expect(filter.isFavorite, isTrue);
  });

  test('in an album and in archive replace display options', () {
    final filter = emptyFilter().copyWith(
      inAlbum: SearchDisplayMode.exclude,
      date: const SearchDateFilter(archive: SearchDisplayMode.include),
    );

    expect(filter.inAlbumFilter, SearchDisplayMode.exclude);
    expect(filter.archiveFilter, SearchDisplayMode.include);
    expect(filter.isArchive, isTrue);
    expect(filter.requiresStructuredFilter, isTrue);
  });

  test('shared with and I am keep include or exclude modes', () {
    final filter = emptyFilter().copyWith(
      sharedWithMe: true,
      sharedWithMode: SearchMatchMode.exclude,
      iAmRole: AlbumUserRole.owner,
      iAmMode: SearchMatchMode.exclude,
    );

    expect(filter.hasAccessExclude, isTrue);
    expect(filter.isAlbumAccessOnly, isTrue);
  });
}
