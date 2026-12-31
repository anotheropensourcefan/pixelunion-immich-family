import 'package:immich_mobile/constants/enums.dart';
import 'package:immich_mobile/domain/models/album/local_album.model.dart';
import 'package:immich_mobile/generated/translations.g.dart';
import 'package:immich_mobile/infrastructure/repositories/local_album.repository.dart';

enum LocalAlbumSortMode {
  name,
  assetCount,
  newestAsset;

  SortLocalAlbumsBy get repositorySort => switch (this) {
    LocalAlbumSortMode.name => SortLocalAlbumsBy.name,
    LocalAlbumSortMode.assetCount => SortLocalAlbumsBy.assetCount,
    LocalAlbumSortMode.newestAsset => SortLocalAlbumsBy.newestAsset,
  };

  SortOrder get defaultOrder => switch (this) {
    LocalAlbumSortMode.name => SortOrder.asc,
    LocalAlbumSortMode.assetCount => SortOrder.desc,
    LocalAlbumSortMode.newestAsset => SortOrder.desc,
  };

  String label(Translations t) => switch (this) {
    LocalAlbumSortMode.name => t.local_album_sort_name,
    LocalAlbumSortMode.assetCount => t.local_album_sort_count,
    LocalAlbumSortMode.newestAsset => t.local_album_sort_newest,
  };

  SortOrder effectiveOrder(bool isReverse) => isReverse ? defaultOrder.reverse() : defaultOrder;
}

class LocalAlbumSort {
  final LocalAlbumSortMode mode;
  final bool isReverse;

  const LocalAlbumSort({this.mode = LocalAlbumSortMode.newestAsset, this.isReverse = false});

  SortLocalAlbumsBy get repositorySort => mode.repositorySort;

  List<LocalAlbum> apply(List<LocalAlbum> albums) {
    final visible = albums.where((album) => album.assetCount > 0).toList();
    if (isReverse) {
      return visible.reversed.toList();
    }
    return visible;
  }
}
