import 'package:flutter_test/flutter_test.dart';
import 'package:immich_mobile/domain/models/asset/base_asset.model.dart';
import 'package:immich_mobile/domain/models/search_result.model.dart';
import 'package:immich_mobile/domain/services/search.service.dart';
import 'package:immich_mobile/infrastructure/repositories/remote_asset.repository.dart';
import 'package:immich_mobile/models/search/search_filter.model.dart';
import 'package:immich_mobile/presentation/pages/search/paginated_search.provider.dart';
import 'package:mocktail/mocktail.dart';

import '../factories/remote_asset_factory.dart';

class MockSearchService extends Mock implements SearchService {}

class MockRemoteAssetRepository extends Mock implements RemoteAssetRepository {}

void main() {
  late MockSearchService searchService;
  late MockRemoteAssetRepository remoteAssetRepository;
  late PaginatedSearchNotifier notifier;

  const filter = SearchFilter(
    people: {},
    location: SearchLocationFilter(),
    camera: SearchCameraFilter(),
    date: SearchDateFilter(),
    display: SearchDisplayFilters(isNotInAlbum: false, isArchive: false, isFavorite: false),
    rating: SearchRatingFilter(),
    mediaType: AssetType.other,
    filename: 'mamie',
  );

  setUpAll(() {
    registerFallbackValue(filter);
    registerFallbackValue(AssetVisibility.timeline);
  });

  setUp(() {
    searchService = MockSearchService();
    remoteAssetRepository = MockRemoteAssetRepository();
    when(
      () => remoteAssetRepository.watchDeletedAssetIds(any(), any()),
    ).thenAnswer((_) => Stream.value(const <String>{}));
    notifier = PaginatedSearchNotifier(searchService, remoteAssetRepository);
  });

  tearDown(() {
    notifier.dispose();
  });

  test('loadAllRemaining pages through every search result', () async {
    final firstPage = [RemoteAssetFactory.create(id: '1'), RemoteAssetFactory.create(id: '2')];
    final secondPage = [RemoteAssetFactory.create(id: '3')];

    when(() => searchService.search(filter, 1)).thenAnswer((_) async => SearchResult(assets: firstPage, nextPage: 2));
    when(() => searchService.search(filter, 2)).thenAnswer((_) async => SearchResult(assets: secondPage));

    await notifier.search(filter);
    expect(notifier.state.assets, firstPage);
    expect(notifier.state.nextPage, 2);

    await notifier.loadAllRemaining();

    expect(notifier.state.assets.map((asset) => (asset as RemoteAsset).id), ['1', '2', '3']);
    expect(notifier.state.nextPage, isNull);
    verify(() => searchService.search(filter, 2)).called(1);
  });
}
