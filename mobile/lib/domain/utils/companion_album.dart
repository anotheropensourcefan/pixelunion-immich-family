import 'package:immich_mobile/domain/models/album/album.model.dart';
import 'package:immich_mobile/domain/utils/album_favorites_naming.dart';
import 'package:immich_mobile/domain/utils/subalbum_name.dart';

/// Pairing between original family albums and their favorites companion albums.
class CompanionAlbumIndex {
  final AlbumFavoritesNaming naming;
  final Map<String, String> parentToCompanion;
  final Map<String, String> companionToParent;
  final Map<String, RemoteAlbum> albumsById;

  const CompanionAlbumIndex({
    required this.naming,
    required this.parentToCompanion,
    required this.companionToParent,
    required this.albumsById,
  });

  factory CompanionAlbumIndex.build({
    required List<RemoteAlbum> albums,
    required AlbumFavoritesNaming naming,
    Map<String, String> storedPairs = const {},
  }) {
    final albumsById = {for (final album in albums) album.id: album};
    final parentToCompanion = <String, String>{};
    final companionToParent = <String, String>{};

    void pair(String parentId, String companionId) {
      if (parentId == companionId || !albumsById.containsKey(parentId) || !albumsById.containsKey(companionId)) {
        return;
      }
      parentToCompanion[parentId] = companionId;
      companionToParent[companionId] = parentId;
    }

    for (final entry in storedPairs.entries) {
      pair(entry.key, entry.value);
    }

    final byOwnerAndName = <String, RemoteAlbum>{};
    for (final album in albums) {
      byOwnerAndName['${album.ownerId}\u0000${album.name}'] = album;
    }

    for (final album in albums) {
      if (parentToCompanion.containsKey(album.id) || companionToParent.containsKey(album.id)) {
        continue;
      }

      final companionName = naming.companionNameFromParent(album.name);
      if (companionName == album.name) {
        continue;
      }

      final companion = byOwnerAndName['${album.ownerId}\u0000$companionName'];
      if (companion != null && companion.id != album.id && !companionToParent.containsKey(companion.id)) {
        pair(album.id, companion.id);
      }
    }

    return CompanionAlbumIndex(
      naming: naming,
      parentToCompanion: parentToCompanion,
      companionToParent: companionToParent,
      albumsById: albumsById,
    );
  }

  bool isCompanion(String albumId) => companionToParent.containsKey(albumId);

  String? companionIdOf(String parentId) => parentToCompanion[parentId];

  String? parentIdOf(String companionId) => companionToParent[companionId];

  RemoteAlbum? companionOf(String parentId) {
    final id = companionIdOf(parentId);
    return id == null ? null : albumsById[id];
  }

  /// Hide a companion when its parent is also in [visible].
  /// Filters that drop the parent still keep a matching companion.
  List<RemoteAlbum> hideCompanions(List<RemoteAlbum> visible) {
    final visibleIds = {for (final album in visible) album.id};
    return [
      for (final album in visible)
        if (!_shouldHide(album.id, visibleIds)) album,
    ];
  }

  bool _shouldHide(String albumId, Set<String> visibleIds) {
    final parentId = parentIdOf(albumId);
    return parentId != null && visibleIds.contains(parentId);
  }

  /// Include a parent when the query matches its companion name.
  List<RemoteAlbum> expandSearchMatches({
    required List<RemoteAlbum> albums,
    required List<RemoteAlbum> filtered,
    required String query,
  }) {
    if (query.isEmpty) {
      return filtered;
    }

    final lowerQuery = query.toLowerCase();
    final filteredIds = {for (final album in filtered) album.id};
    final extra = <RemoteAlbum>[];

    for (final album in albums) {
      if (filteredIds.contains(album.id)) {
        continue;
      }
      final companion = companionOf(album.id);
      if (companion == null) {
        continue;
      }
      if (companion.name.toLowerCase().contains(lowerQuery) ||
          naming.familyName(companion.name, isCompanion: true).toLowerCase().contains(lowerQuery)) {
        extra.add(album);
      }
    }

    return extra.isEmpty ? filtered : [...filtered, ...extra];
  }

  String displayName(RemoteAlbum album) {
    return naming.familyName(album.name, isCompanion: isCompanion(album.id));
  }

  String uiName(RemoteAlbum album, List<RemoteAlbum> albums) {
    final familyAlbums = [for (final item in albums) item.copyWith(name: displayName(item))];
    final familyAlbum = album.copyWith(name: displayName(album));
    return SubalbumName.displayName(familyAlbum, familyAlbums);
  }
}

class AlbumShareInvite {
  final List<String> userIds;
  final AlbumUserRole role;
  final bool favoritesOnly;

  const AlbumShareInvite({required this.userIds, required this.role, this.favoritesOnly = false});
}
