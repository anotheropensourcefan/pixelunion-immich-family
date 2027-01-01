import 'package:flutter_test/flutter_test.dart';
import 'package:immich_mobile/domain/models/asset/base_asset.model.dart';
import 'package:immich_mobile/domain/models/person.model.dart';
import 'package:immich_mobile/domain/models/album/album.model.dart';
import 'package:immich_mobile/models/search/search_filter.model.dart';
import 'package:immich_mobile/utils/auto_album_filter_codec.dart';
import 'package:immich_mobile/utils/option.dart';

void main() {
  test('round-trips a person SearchFilter used for an automatic album', () {
    final filter = SearchFilter(
      people: {
        const SearchPersonSelection(
          person: Person(id: 'p1', name: 'Mamie'),
        ),
      },
      location: const SearchLocationFilter(),
      camera: const SearchCameraFilter(),
      date: const SearchDateFilter(),
      display: const SearchDisplayFilters(),
      rating: const SearchRatingFilter(),
      mediaType: AssetType.other,
      onlyThisPerson: true,
    );

    final restored = decodeSearchFilter(encodeSearchFilter(filter));

    expect(restored.onlyThisPerson, isTrue);
    expect(restored.people.single.person.id, 'p1');
    expect(restored.people.single.person.name, 'Mamie');
  });

  test('round-trips rating, dates, and exclude modes', () {
    final filter = SearchFilter(
      filename: 'scan',
      filenameMode: SearchMatchMode.exclude,
      people: {},
      location: const SearchLocationFilter(city: 'Lyon', mode: SearchMatchMode.exclude),
      camera: const SearchCameraFilter(),
      date: SearchDateFilter(takenAfter: DateTime.utc(2024, 1, 2), takenBefore: DateTime.utc(2024, 1, 3)),
      display: const SearchDisplayFilters(favorite: SearchDisplayMode.include),
      rating: const SearchRatingFilter(rating: Option.some(5), mode: SearchMatchMode.exclude),
      mediaType: AssetType.image,
    );

    final restored = decodeSearchFilter(encodeSearchFilter(filter));

    expect(restored.filename, 'scan');
    expect(restored.filenameMode, SearchMatchMode.exclude);
    expect(restored.location.city, 'Lyon');
    expect(restored.location.mode, SearchMatchMode.exclude);
    expect(restored.rating.rating.unwrapOrNull, 5);
    expect(restored.display.favorite, SearchDisplayMode.include);
    expect(restored.mediaType, AssetType.image);
  });

  test('round-trips shared-with and I-am Search fields without dropping them', () {
    const filter = SearchFilter(
      people: {},
      location: SearchLocationFilter(),
      camera: SearchCameraFilter(),
      date: SearchDateFilter(),
      display: SearchDisplayFilters(),
      rating: SearchRatingFilter(),
      mediaType: AssetType.other,
      filename: 'scan',
      sharedWithMe: true,
      sharedWithUserId: 'u2',
      sharedWithUserName: 'Mamie',
      resolvedAccessAlbumIds: ['album-a'],
    );

    final restored = decodeSearchFilter(encodeSearchFilter(filter));

    expect(restored.sharedWithMe, isTrue);
    expect(restored.sharedWithUserId, 'u2');
    expect(restored.sharedWithUserName, 'Mamie');
    expect(restored.resolvedAccessAlbumIds, ['album-a']);
  });

  test('round-trips star compares, favorites, in an album, archive, and access modes', () {
    final filter = SearchFilter.empty().copyWith(
      rating: const SearchRatingFilter(
        rating: Option.some(4),
        compares: {SearchRatingCompare.equal, SearchRatingCompare.greater},
        favorite: SearchDisplayMode.include,
      ),
      inAlbum: SearchDisplayMode.exclude,
      date: const SearchDateFilter(archive: SearchDisplayMode.include),
      sharedWithMe: true,
      sharedWithMode: SearchMatchMode.exclude,
      iAmRole: AlbumUserRole.editor,
      iAmMode: SearchMatchMode.exclude,
    );

    final restored = decodeSearchFilter(encodeSearchFilter(filter));

    expect(restored.rating.effectiveCompares, {SearchRatingCompare.equal, SearchRatingCompare.greater});
    expect(restored.favoriteFilter, SearchDisplayMode.include);
    expect(restored.inAlbumFilter, SearchDisplayMode.exclude);
    expect(restored.archiveFilter, SearchDisplayMode.include);
    expect(restored.sharedWithMode, SearchMatchMode.exclude);
    expect(restored.iAmMode, SearchMatchMode.exclude);
  });
}
