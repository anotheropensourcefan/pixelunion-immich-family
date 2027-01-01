import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:immich_mobile/domain/models/asset/base_asset.model.dart';
import 'package:immich_mobile/domain/models/person.model.dart';
import 'package:immich_mobile/models/search/search_filter.model.dart';
import 'package:immich_mobile/models/search/structured_search_filter.dart';
import 'package:immich_mobile/utils/option.dart';
import 'package:openapi/api.dart' as api;

import '../factories/remote_album_factory.dart';

SearchFilter baseFilter({
  Set<SearchPersonSelection> people = const {},
  Set<SearchAlbumSelection> albums = const {},
  bool onlyThisPerson = false,
  bool noPeople = false,
  SearchLocationFilter location = const SearchLocationFilter(),
  SearchMatchMode filenameMode = SearchMatchMode.include,
  String? filename,
}) {
  return SearchFilter(
    people: people,
    albums: albums,
    location: location,
    camera: const SearchCameraFilter(),
    date: const SearchDateFilter(),
    display: const SearchDisplayFilters(),
    rating: const SearchRatingFilter(),
    mediaType: AssetType.other,
    onlyThisPerson: onlyThisPerson,
    noPeople: noPeople,
    filename: filename,
    filenameMode: filenameMode,
  );
}

Map<String, dynamic> payload(api.SearchFilter filter) =>
    jsonDecode(jsonEncode(filter.toJson())) as Map<String, dynamic>;

void main() {
  test('maps included people and albums to all, excluded people to none', () {
    final filter = baseFilter(
      people: {
        const SearchPersonSelection(
          person: Person(id: 'mamie', name: 'Mamie'),
        ),
        const SearchPersonSelection(
          person: Person(id: 'papa', name: 'Papa'),
          mode: SearchMatchMode.exclude,
        ),
      },
      albums: {
        SearchAlbumSelection(
          album: RemoteAlbumFactory.create(id: 'album-1', name: 'Vacances'),
        ),
      },
    );

    final structured = toStructuredSearchFilter(filter);
    final json = payload(structured);

    expect(json['personIds'], {
      'all': ['mamie'],
      'none': ['papa'],
    });
    expect(json['albumIds'], {
      'all': ['album-1'],
    });
    expect(json.containsKey('or'), isFalse);
    expect(structured.albumIds.value?.any.isPresent, isFalse);
    expect(structured.personIds.value?.any.isPresent, isFalse);
  });

  test('expands only this person by excluding every other known person', () {
    final filter = baseFilter(
      people: {
        const SearchPersonSelection(
          person: Person(id: 'mamie', name: 'Mamie'),
        ),
      },
      onlyThisPerson: true,
    );

    final json = payload(toStructuredSearchFilter(filter, allPersonIds: ['mamie', 'papa', 'tonton']));

    expect(json['personIds']['all'], ['mamie']);
    expect(json['personIds']['none'], ['papa', 'tonton']);
  });

  test('maps photos with no person to hasPeople false', () {
    final json = payload(toStructuredSearchFilter(baseFilter(noPeople: true)));

    expect(json['hasPeople'], {'eq': false});
    expect(json.containsKey('personIds'), isFalse);
  });

  test('maps excluded location and filename without empty operator arrays', () {
    final json = payload(
      toStructuredSearchFilter(
        baseFilter(
          location: const SearchLocationFilter(city: 'Paris', mode: SearchMatchMode.exclude),
          filename: 'IMG_',
          filenameMode: SearchMatchMode.exclude,
        ),
      ),
    );

    expect(json['city'], {'ne': 'Paris'});
    expect(json['originalFileName'], {'notLike': 'IMG_'});
    expect((json['city'] as Map).containsKey('in'), isFalse);
  });

  test('maps shared-with and I am album ids to any, keeping picker albums in all', () {
    final filter = baseFilter(
      albums: {
        SearchAlbumSelection(
          album: RemoteAlbumFactory.create(id: 'album-picked', name: 'Vacances'),
        ),
      },
    ).copyWith(resolvedAccessAlbumIds: ['album-shared-1', 'album-shared-2'], sharedWithMe: true);

    final json = payload(toStructuredSearchFilter(filter));

    expect(json['albumIds'], {
      'all': ['album-picked'],
      'any': ['album-shared-1', 'album-shared-2'],
    });
  });

  test('omits unused ids operators from the generated payload', () {
    final ids = idsFilter(all: ['a']);
    expect(ids!.toJson(), {
      'all': ['a'],
    });

    final visibility = toStructuredSearchFilter(baseFilter()).visibility.value!;
    expect(visibility.toJson().keys, ['eq']);
    expect(visibility.eq.value, api.AssetVisibility.timeline);
  });

  test('maps star rating plus and equals to greater-or-equal', () {
    final json = payload(
      toStructuredSearchFilter(
        baseFilter().copyWith(
          rating: const SearchRatingFilter(
            rating: Option.some(3),
            compares: {SearchRatingCompare.equal, SearchRatingCompare.greater},
          ),
        ),
      ),
    );

    expect(json['rating'], {'gte': 3});
  });

  test('maps favorites, in an album, and archive from their new homes', () {
    final json = payload(
      toStructuredSearchFilter(
        baseFilter().copyWith(
          rating: const SearchRatingFilter(favorite: SearchDisplayMode.exclude),
          inAlbum: SearchDisplayMode.include,
          date: const SearchDateFilter(archive: SearchDisplayMode.include),
        ),
      ),
    );

    expect(json['isFavorite'], {'eq': false});
    expect(json['hasAlbums'], {'eq': true});
    expect(toStructuredSearchFilter(
      baseFilter().copyWith(date: const SearchDateFilter(archive: SearchDisplayMode.include)),
    ).visibility.value?.eq.value, api.AssetVisibility.archive);
  });

  test('maps excluded shared-with album ids to none', () {
    final json = payload(
      toStructuredSearchFilter(
        baseFilter().copyWith(
          sharedWithMe: true,
          sharedWithMode: SearchMatchMode.exclude,
          resolvedExcludedAccessAlbumIds: ['album-shared'],
        ),
      ),
    );

    expect(json['albumIds'], {
      'none': ['album-shared'],
    });
  });
}
