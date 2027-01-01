import 'package:flutter_test/flutter_test.dart';
import 'package:immich_mobile/domain/models/asset/base_asset.model.dart';
import 'package:immich_mobile/domain/models/person.model.dart';
import 'package:immich_mobile/domain/search/local_search_filter.dart';
import 'package:immich_mobile/models/search/search_filter.model.dart';
import 'package:immich_mobile/utils/option.dart';

import '../factories/remote_album_factory.dart';

LocalFilterAsset asset({
  String id = 'asset-1',
  bool favorite = false,
  int? rating = 3,
  Set<String> personIds = const {'mamie'},
  Set<String> albumIds = const {'album-1'},
  AssetVisibility visibility = AssetVisibility.timeline,
}) {
  return LocalFilterAsset(
    id: id,
    name: 'photo.jpg',
    type: AssetType.image,
    createdAt: DateTime.utc(2024, 6, 1),
    isFavorite: favorite,
    visibility: visibility,
    rating: rating,
    city: 'Paris',
    personIds: personIds,
    albumIds: albumIds,
  );
}

void main() {
  test('keeps a favorite photo rated at least 3 stars', () {
    final filter = SearchFilter.empty().copyWith(
      rating: const SearchRatingFilter(
        rating: Option.some(3),
        compares: {SearchRatingCompare.equal, SearchRatingCompare.greater},
        favorite: SearchDisplayMode.include,
      ),
    );

    expect(localAssetMatchesFilter(asset(favorite: true, rating: 4), filter), isTrue);
    expect(localAssetMatchesFilter(asset(favorite: true, rating: 2), filter), isFalse);
    expect(localAssetMatchesFilter(asset(favorite: false, rating: 5), filter), isFalse);
  });

  test('excludes photos that are not in an album and archived photos', () {
    final inAlbum = SearchFilter.empty().copyWith(inAlbum: SearchDisplayMode.include);
    final notArchived = SearchFilter.empty().copyWith(date: const SearchDateFilter(archive: SearchDisplayMode.exclude));

    expect(localAssetMatchesFilter(asset(albumIds: {'album-1'}), inAlbum), isTrue);
    expect(localAssetMatchesFilter(asset(albumIds: {}), inAlbum), isFalse);
    expect(localAssetMatchesFilter(asset(visibility: AssetVisibility.archive), notArchived), isFalse);
  });

  test('keeps person include and exclude behavior', () {
    final filter = SearchFilter.empty().copyWith(
      people: {
        const SearchPersonSelection(person: Person(id: 'mamie', name: 'Mamie')),
        const SearchPersonSelection(
          person: Person(id: 'papa', name: 'Papa'),
          mode: SearchMatchMode.exclude,
        ),
      },
    );

    expect(localAssetMatchesFilter(asset(personIds: {'mamie'}), filter), isTrue);
    expect(localAssetMatchesFilter(asset(personIds: {'mamie', 'papa'}), filter), isFalse);
  });

  test('restricts photos to included albums and access albums', () {
    final album = RemoteAlbumFactory.create(id: 'album-1', name: 'Vacances');
    final filter = SearchFilter.empty().copyWith(
      albums: {SearchAlbumSelection(album: album)},
      resolvedAccessAlbumIds: ['album-1'],
    );

    expect(localAssetMatchesFilter(asset(albumIds: {'album-1'}), filter), isTrue);
    expect(localAssetMatchesFilter(asset(albumIds: {'album-2'}), filter), isFalse);
  });
}
