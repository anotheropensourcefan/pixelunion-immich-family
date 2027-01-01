import 'package:flutter_test/flutter_test.dart';
import 'package:immich_mobile/domain/models/album/album.model.dart';
import 'package:immich_mobile/domain/models/asset/base_asset.model.dart';
import 'package:immich_mobile/domain/services/search.service.dart';
import 'package:immich_mobile/infrastructure/repositories/search_api.repository.dart';
import 'package:immich_mobile/models/search/search_filter.model.dart';
import 'package:mocktail/mocktail.dart';

import '../factories/remote_asset_factory.dart';

class MockSearchApiRepository extends Mock implements SearchApiRepository {}

SearchFilter accessFilter({bool sharedWithMe = false, String? sharedWithUserId, AlbumUserRole? iAmRole}) {
  return SearchFilter(
    people: {},
    location: const SearchLocationFilter(),
    camera: const SearchCameraFilter(),
    date: const SearchDateFilter(),
    display: const SearchDisplayFilters(),
    rating: const SearchRatingFilter(),
    mediaType: AssetType.other,
    sharedWithMe: sharedWithMe,
    sharedWithUserId: sharedWithUserId,
    iAmRole: iAmRole,
  );
}

void main() {
  late MockSearchApiRepository api;
  late SearchService service;
  late List<String> loadedAlbumIds;

  setUpAll(() {
    registerFallbackValue(accessFilter(sharedWithMe: true));
  });

  setUp(() {
    api = MockSearchApiRepository();
    loadedAlbumIds = [];
    service = SearchService(
      api,
      currentUserId: () => 'me',
      loadAccessAlbumIds: ({required currentUserId, required sharedWithMe, sharedWithUserId, iAmRole}) async {
        loadedAlbumIds = sharedWithMe ? ['album-shared'] : ['album-role'];
        if (sharedWithUserId != null) {
          loadedAlbumIds = ['album-person'];
        }
        if (iAmRole != null && sharedWithMe) {
          loadedAlbumIds = ['album-shared-viewer'];
        }
        return loadedAlbumIds;
      },
      loadAccessAssets: (albumIds, {required archive}) async {
        return [RemoteAssetFactory.create(id: 'asset-1')];
      },
    );
  });

  test('returns local album photos when only Shared with is set', () async {
    final result = await service.search(accessFilter(sharedWithMe: true), '');

    expect(result?.assets, hasLength(1));
    expect(result?.nextPage, isNull);
    verifyNever(() => api.search(any(), any()));
  });

  test('returns no photos when Shared with matches no albums', () async {
    service = SearchService(
      api,
      currentUserId: () => 'me',
      loadAccessAlbumIds: ({required currentUserId, required sharedWithMe, sharedWithUserId, iAmRole}) async =>
          const [],
      loadAccessAssets: (albumIds, {required archive}) async => [RemoteAssetFactory.create()],
    );

    final result = await service.search(accessFilter(sharedWithMe: true), '');

    expect(result?.assets, isEmpty);
    verifyNever(() => api.search(any(), any()));
  });

  test('sends resolved album ids to the search API when combined with other filters', () async {
    when(() => api.search(any(), any())).thenAnswer((_) async => null);

    final filter = accessFilter(iAmRole: AlbumUserRole.owner).copyWith(filename: 'mamie');
    await service.search(filter, '');

    final captured = verify(() => api.search(captureAny(), '')).captured.single as SearchFilter;
    expect(captured.resolvedAccessAlbumIds, ['album-role']);
    expect(captured.filename, 'mamie');
  });

  test('sends excluded access album ids when Shared with is excluded', () async {
    when(() => api.search(any(), any())).thenAnswer((_) async => null);

    await service.search(accessFilter(sharedWithMe: true).copyWith(sharedWithMode: SearchMatchMode.exclude), '');

    final captured = verify(() => api.search(captureAny(), '')).captured.single as SearchFilter;
    expect(captured.resolvedExcludedAccessAlbumIds, ['album-shared']);
    expect(captured.resolvedAccessAlbumIds, isEmpty);
  });
}
