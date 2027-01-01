import 'package:flutter_test/flutter_test.dart';
import 'package:immich_mobile/domain/models/asset/base_asset.model.dart';
import 'package:immich_mobile/domain/models/search_result.model.dart';
import 'package:immich_mobile/domain/services/auto_album.service.dart';
import 'package:immich_mobile/domain/services/remote_album.service.dart';
import 'package:immich_mobile/domain/services/search.service.dart';
import 'package:immich_mobile/infrastructure/repositories/auto_album.repository.dart';
import 'package:immich_mobile/models/auto_album/auto_album.model.dart';
import 'package:immich_mobile/models/search/search_filter.model.dart';
import 'package:mocktail/mocktail.dart';

import '../factories/remote_album_factory.dart';
import '../factories/remote_asset_factory.dart';
import '../factories/user_factory.dart';

class MockSearchService extends Mock implements SearchService {}

class MockRemoteAlbumService extends Mock implements RemoteAlbumService {}

void main() {
  late MockSearchService searchService;
  late MockRemoteAlbumService albumService;
  late MemoryAutoAlbumPersistence persistence;
  late AutoAlbumService sut;

  const filter = SearchFilter(
    people: {},
    location: SearchLocationFilter(),
    camera: SearchCameraFilter(),
    date: SearchDateFilter(),
    display: SearchDisplayFilters(),
    rating: SearchRatingFilter(),
    mediaType: AssetType.other,
    filename: 'mamie',
  );

  setUpAll(() {
    registerFallbackValue(filter);
    registerFallbackValue(<String>[]);
    registerFallbackValue(UserFactory.createDto());
    registerFallbackValue('');
  });

  setUp(() {
    searchService = MockSearchService();
    albumService = MockRemoteAlbumService();
    persistence = MemoryAutoAlbumPersistence();
    sut = AutoAlbumService(searchService, albumService, persistence);
    when(() => albumService.get(any())).thenAnswer((invocation) async {
      final id = invocation.positionalArguments.first as String;
      return RemoteAlbumFactory.create(id: id);
    });
    when(() => albumService.getAll()).thenAnswer((_) async => [RemoteAlbumFactory.create(id: 'album-1')]);
    when(
      () => albumService.updateAlbum(any(), description: any(named: 'description')),
    ).thenAnswer((invocation) async {
      final id = invocation.positionalArguments.first as String;
      return RemoteAlbumFactory.create(id: id, description: invocation.namedArguments[#description] as String?);
    });
  });

  test('creates a normal album from every matching search page', () async {
    final owner = UserFactory.createDto();
    final album = RemoteAlbumFactory.create(id: 'album-1', name: 'Mamie');
    when(() => searchService.searchOrThrow(filter, '')).thenAnswer(
      (_) async => SearchResult(
        assets: [RemoteAssetFactory.create(id: 'a1')],
        nextPage: 'page-2',
      ),
    );
    when(
      () => searchService.searchOrThrow(filter, 'page-2'),
    ).thenAnswer((_) async => SearchResult(assets: [RemoteAssetFactory.create(id: 'a2')], nextPage: null));
    when(
      () => albumService.createAlbum(
        title: 'Mamie',
        owner: owner,
        assetIds: any(named: 'assetIds'),
      ),
    ).thenAnswer((_) async => album);
    when(
      () => albumService.addAssets(
        albumId: 'album-1',
        assetIds: any(named: 'assetIds'),
      ),
    ).thenAnswer((_) async => (added: 2, failed: 0));

    final created = await sut.create(name: 'Mamie', owner: owner, filter: filter, keepManualAdds: true);

    expect(created.id, 'album-1');
    expect(sut.recordFor('album-1')?.filter.filename, 'mamie');
    expect(sut.recordFor('album-1')?.keepManualAdds, isTrue);
    verify(() => albumService.updateAlbum(created.id, description: any(named: 'description'))).called(1);
    verify(
      () => albumService.createAlbum(
        title: 'Mamie',
        owner: owner,
        assetIds: [],
      ),
    ).called(1);
    final captured =
        verify(
              () => albumService.addAssets(
                albumId: 'album-1',
                assetIds: captureAny(named: 'assetIds'),
              ),
            ).captured.single
            as List<String>;
    expect(captured, containsAll(['a1', 'a2']));
  });

  test('sync adds new matches and removes photos that stopped matching', () async {
    persistence.records = {
      'album-1': const AutoAlbumRecord(
        albumId: 'album-1',
        filter: filter,
        autoAddedIds: {'old'},
        lastMatchIds: {'old'},
      ),
    };
    when(() => albumService.get('album-1')).thenAnswer((_) async => RemoteAlbumFactory.create(id: 'album-1'));
    when(
      () => searchService.searchOrThrow(filter, ''),
    ).thenAnswer((_) async => SearchResult(assets: [RemoteAssetFactory.create(id: 'new')], nextPage: null));
    when(() => albumService.getAssets('album-1')).thenAnswer((_) async => [RemoteAssetFactory.create(id: 'old')]);
    when(
      () => albumService.addAssets(
        albumId: 'album-1',
        assetIds: any(named: 'assetIds'),
      ),
    ).thenAnswer((_) async => (added: 1, failed: 0));
    when(
      () => albumService.removeAssets(
        albumId: 'album-1',
        assetIds: any(named: 'assetIds'),
      ),
    ).thenAnswer((_) async => 1);

    await sut.syncAlbum('album-1');

    final added =
        verify(
              () => albumService.addAssets(
                albumId: 'album-1',
                assetIds: captureAny(named: 'assetIds'),
              ),
            ).captured.single
            as List<String>;
    final removed =
        verify(
              () => albumService.removeAssets(
                albumId: 'album-1',
                assetIds: captureAny(named: 'assetIds'),
              ),
            ).captured.single
            as List<String>;
    expect(added, ['new']);
    expect(removed, ['old']);
  });

  test('replacing filters keeps the same album and only swaps the saved Search', () async {
    persistence.records = {
      'album-1': const AutoAlbumRecord(albumId: 'album-1', filter: filter, autoAddedIds: {'a1'}, lastMatchIds: {'a1'}),
    };
    const nextFilter = SearchFilter(
      people: {},
      location: SearchLocationFilter(),
      camera: SearchCameraFilter(),
      date: SearchDateFilter(),
      display: SearchDisplayFilters(),
      rating: SearchRatingFilter(),
      mediaType: AssetType.other,
      filename: 'papa',
    );
    when(() => albumService.get('album-1')).thenAnswer((_) async => RemoteAlbumFactory.create(id: 'album-1'));
    when(
      () => searchService.searchOrThrow(nextFilter, ''),
    ).thenAnswer((_) async => SearchResult(assets: [RemoteAssetFactory.create(id: 'a1')], nextPage: null));
    when(() => albumService.getAssets('album-1')).thenAnswer((_) async => [RemoteAssetFactory.create(id: 'a1')]);

    await sut.replaceFilters('album-1', nextFilter);

    expect(sut.recordFor('album-1')?.filter.filename, 'papa');
    verifyNever(
      () => albumService.createAlbum(
        title: any(named: 'title'),
        owner: any(named: 'owner'),
        assetIds: any(named: 'assetIds'),
      ),
    );
  });

  test('loads filter rules from the hidden album description', () async {
    persistence.records = {};
    when(() => albumService.getAll()).thenAnswer(
      (_) async => [
        RemoteAlbumFactory.create(
          id: 'album-1',
          description: 'Visible\n--- filename : "mamie" ---',
        ),
      ],
    );

    await sut.discoverFromAlbums();

    expect(sut.recordFor('album-1')?.filter.filename, 'mamie');
    expect(sut.recordFor('album-1')?.keepManualAdds, isTrue);
  });

  test('does not change album membership when the saved Search fails', () async {
    persistence.records = {
      'album-1': const AutoAlbumRecord(
        albumId: 'album-1',
        filter: filter,
        autoAddedIds: {'old'},
        lastMatchIds: {'old'},
      ),
    };
    when(() => albumService.get('album-1')).thenAnswer((_) async => RemoteAlbumFactory.create(id: 'album-1'));
    when(() => searchService.searchOrThrow(filter, '')).thenThrow(Exception('offline'));

    await expectLater(sut.syncAlbum('album-1'), throwsException);

    verifyNever(
      () => albumService.addAssets(
        albumId: any(named: 'albumId'),
        assetIds: any(named: 'assetIds'),
      ),
    );
    verifyNever(
      () => albumService.removeAssets(
        albumId: any(named: 'albumId'),
        assetIds: any(named: 'assetIds'),
      ),
    );
    expect(sut.recordFor('album-1')?.lastMatchIds, {'old'});
  });
}
