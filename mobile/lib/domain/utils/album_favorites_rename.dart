import 'package:immich_mobile/domain/utils/album_favorites_naming.dart';

/// Computes album names after a favorites naming convention change.
class AlbumFavoritesRename {
  static bool namingEquals(AlbumFavoritesNaming left, AlbumFavoritesNaming right) {
    return left.markTarget == right.markTarget && left.position == right.position && left.marker == right.marker;
  }

  static bool hasMarker(String name, AlbumFavoritesNaming naming) {
    if (naming.marker.isEmpty) {
      return false;
    }
    return naming.position == AlbumFavoritesMarkerPosition.prefix
        ? name.startsWith(naming.marker) && name.length > naming.marker.length
        : name.endsWith(naming.marker) && name.length > naming.marker.length;
  }

  /// Family name after removing the old marker from the album that used it.
  static String familyNameAfterOldConvention({
    required String currentName,
    required bool isCompanion,
    required AlbumFavoritesNaming oldNaming,
  }) {
    final marked = isCompanion
        ? oldNaming.markTarget == AlbumFavoritesMarkTarget.favorites
        : oldNaming.markTarget == AlbumFavoritesMarkTarget.original;
    if (marked || hasMarker(currentName, oldNaming)) {
      return oldNaming.stripMarker(currentName);
    }
    return currentName;
  }

  static String renamedName({
    required String currentName,
    required bool isCompanion,
    required AlbumFavoritesNaming oldNaming,
    required AlbumFavoritesNaming newNaming,
  }) {
    final family = familyNameAfterOldConvention(
      currentName: currentName,
      isCompanion: isCompanion,
      oldNaming: oldNaming,
    );
    return isCompanion ? newNaming.companionServerName(family) : newNaming.parentServerName(family);
  }
}
