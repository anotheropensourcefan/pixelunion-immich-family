import 'package:flutter_test/flutter_test.dart';
import 'package:immich_mobile/domain/models/album/local_album_sort.dart';
import 'package:immich_mobile/infrastructure/repositories/local_album.repository.dart';

import '../factories/local_album_factory.dart';

void main() {
  final camera = LocalAlbumFactory.create(id: 'camera', name: 'Camera', assetCount: 12);
  final downloads = LocalAlbumFactory.create(id: 'downloads', name: 'Downloads', assetCount: 3);
  final empty = LocalAlbumFactory.create(id: 'empty', name: 'Empty', assetCount: 0);
  final screenshots = LocalAlbumFactory.create(id: 'screenshots', name: 'Screenshots', assetCount: 8);

  test('maps sort modes onto the repository order keys', () {
    expect(LocalAlbumSortMode.name.repositorySort, SortLocalAlbumsBy.name);
    expect(LocalAlbumSortMode.assetCount.repositorySort, SortLocalAlbumsBy.assetCount);
    expect(LocalAlbumSortMode.newestAsset.repositorySort, SortLocalAlbumsBy.newestAsset);
  });

  test('hides empty folders and keeps the repository order by default', () {
    const sort = LocalAlbumSort();

    expect(sort.repositorySort, SortLocalAlbumsBy.newestAsset);
    expect(sort.apply([camera, empty, downloads, screenshots]), [camera, downloads, screenshots]);
  });

  test('reverses the current folder order', () {
    const sort = LocalAlbumSort(mode: LocalAlbumSortMode.name, isReverse: true);

    expect(sort.apply([camera, downloads, screenshots]), [screenshots, downloads, camera]);
  });
}
