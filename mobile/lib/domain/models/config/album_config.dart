import 'package:flutter/foundation.dart';
import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:immich_mobile/domain/models/album/local_album_sort.dart';
import 'package:immich_mobile/domain/utils/album_favorites_naming.dart';
import 'package:immich_mobile/providers/album/album_sort_by_options.provider.dart';

part 'album_config.freezed.dart';

@freezed
abstract class AlbumConfig with _$AlbumConfig {
  const AlbumConfig._();

  const factory AlbumConfig({
    @Default(AlbumSortMode.mostRecent) AlbumSortMode sortMode,
    @Default(true) bool isReverse,
    @Default(false) bool isGrid,
    @Default(LocalAlbumSortMode.newestAsset) LocalAlbumSortMode localSortMode,
    @Default(false) bool localIsReverse,
    @Default(AlbumFavoritesMarkTarget.favorites) AlbumFavoritesMarkTarget favoritesMarkTarget,
    @Default(AlbumFavoritesMarkerPosition.suffix) AlbumFavoritesMarkerPosition favoritesMarkerPosition,
    @Default(AlbumFavoritesNaming.defaultMarker) String favoritesMarkerText,
    @Default(<String, String>{}) Map<String, String> companionAlbumIds,
  }) = _AlbumConfig;

  AlbumFavoritesNaming get favoritesNaming => AlbumFavoritesNaming(
    markTarget: favoritesMarkTarget,
    position: favoritesMarkerPosition,
    marker: favoritesMarkerText,
  );
}
