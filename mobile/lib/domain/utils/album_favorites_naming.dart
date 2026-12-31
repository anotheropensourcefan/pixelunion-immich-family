/// One-time naming rule for favorites companion albums.
enum AlbumFavoritesMarkTarget { original, favorites }

enum AlbumFavoritesMarkerPosition { prefix, suffix }

class AlbumFavoritesNaming {
  static const defaultMarker = ' 🤍';

  final AlbumFavoritesMarkTarget markTarget;
  final AlbumFavoritesMarkerPosition position;
  final String marker;

  const AlbumFavoritesNaming({
    this.markTarget = AlbumFavoritesMarkTarget.favorites,
    this.position = AlbumFavoritesMarkerPosition.suffix,
    this.marker = defaultMarker,
  });

  String applyMarker(String baseName) {
    if (marker.isEmpty) {
      return baseName;
    }
    return position == AlbumFavoritesMarkerPosition.prefix ? '$marker$baseName' : '$baseName$marker';
  }

  String stripMarker(String name) {
    if (marker.isEmpty) {
      return name;
    }
    if (position == AlbumFavoritesMarkerPosition.prefix && name.startsWith(marker) && name.length > marker.length) {
      return name.substring(marker.length);
    }
    if (position == AlbumFavoritesMarkerPosition.suffix && name.endsWith(marker) && name.length > marker.length) {
      return name.substring(0, name.length - marker.length);
    }
    return name;
  }

  /// Family-facing name shown in the Android app.
  String familyName(String albumName, {required bool isCompanion}) {
    final marked = isCompanion
        ? markTarget == AlbumFavoritesMarkTarget.favorites
        : markTarget == AlbumFavoritesMarkTarget.original;
    return marked ? stripMarker(albumName) : albumName;
  }

  String parentServerName(String familyName) {
    return markTarget == AlbumFavoritesMarkTarget.original ? applyMarker(familyName) : familyName;
  }

  String companionServerName(String familyName) {
    return markTarget == AlbumFavoritesMarkTarget.favorites ? applyMarker(familyName) : familyName;
  }

  String companionNameFromParent(String parentName) {
    return companionServerName(stripMarker(parentName));
  }

  String parentNameFromCompanion(String companionName) {
    return parentServerName(stripMarker(companionName));
  }

  String parentServerNameFromTyped(String typedTitle) {
    return parentServerName(stripMarker(typedTitle));
  }

  String companionServerNameFromTyped(String typedTitle) {
    return companionServerName(stripMarker(typedTitle));
  }
}
