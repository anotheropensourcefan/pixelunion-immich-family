import 'package:immich_mobile/domain/models/album/album.model.dart';
import 'package:immich_mobile/domain/models/user.model.dart';
import 'package:immich_mobile/domain/services/remote_album.service.dart';
import 'package:immich_mobile/domain/utils/album_favorites_naming.dart';
import 'package:immich_mobile/domain/utils/album_favorites_rename.dart';
import 'package:immich_mobile/domain/utils/companion_album.dart';
import 'package:immich_mobile/domain/utils/subalbum_name.dart';
import 'package:immich_mobile/infrastructure/repositories/remote_album.repository.dart';
import 'package:immich_mobile/infrastructure/repositories/settings.repository.dart';
import 'package:logging/logging.dart';

class CompanionAlbumService {
  static final _logger = Logger('CompanionAlbumService');

  final RemoteAlbumService _albumService;
  final RemoteAlbumRepository _repository;
  final SettingsRepository _settings;
  final UserDto? Function() _currentUser;
  bool _syncing = false;

  CompanionAlbumService(this._albumService, this._repository, this._settings, this._currentUser);

  AlbumFavoritesNaming get naming => _settings.appConfig.album.favoritesNaming;

  Map<String, String> get storedPairs => Map<String, String>.from(_settings.appConfig.album.companionAlbumIds);

  Future<CompanionAlbumIndex> buildIndex() async {
    return CompanionAlbumIndex.build(albums: await _albumService.getAll(), naming: naming, storedPairs: storedPairs);
  }

  Future<void> savePairs(Map<String, String> pairs) {
    return _settings.write(.albumCompanionAlbumIds, pairs);
  }

  Future<RemoteAlbum> ensureCompanion(RemoteAlbum parent) async {
    final owner = _requireOwner(parent);
    final index = await buildIndex();
    var companion = index.companionOf(parent.id);
    final expectedName = naming.companionNameFromParent(parent.name);

    if (companion != null) {
      if (companion.name != expectedName) {
        companion = await _albumService.updateAlbum(companion.id, name: expectedName);
      }
      await _rememberPair(parent.id, companion.id);
      await syncMembership(parent.id, companion.id);
      return (await _albumService.get(companion.id)) ?? companion;
    }

    final favoriteIds = await _repository.getFavoriteAssetIds(parent.id);
    companion = await _albumService.createAlbum(title: expectedName, owner: owner, assetIds: favoriteIds);
    await _rememberPair(parent.id, companion.id);
    return companion;
  }

  Future<void> syncExisting({bool renameCompanions = true}) async {
    final user = _currentUser();
    if (user == null) {
      return;
    }

    final albums = await _albumService.getAll();
    final index = CompanionAlbumIndex.build(albums: albums, naming: naming, storedPairs: storedPairs);

    for (final album in albums) {
      if (album.ownerId != user.id || index.isCompanion(album.id)) {
        continue;
      }

      final companion = index.companionOf(album.id);
      if (companion == null) {
        continue;
      }

      try {
        final expectedName = naming.companionNameFromParent(album.name);
        if (renameCompanions && companion.name != expectedName) {
          await _albumService.updateAlbum(companion.id, name: expectedName);
        }
        await _rememberPair(album.id, companion.id);
        await syncMembership(album.id, companion.id);
      } catch (error, stack) {
        _logger.warning('Failed to sync companion album for ${album.id}', error, stack);
      }
    }
  }

  Future<void> syncParentIfPresent(String albumId) async {
    if (_syncing) {
      return;
    }

    final user = _currentUser();
    if (user == null) {
      return;
    }

    final album = await _albumService.get(albumId);
    if (album == null) {
      return;
    }

    final index = await buildIndex();
    final parentId = index.isCompanion(albumId) ? index.parentIdOf(albumId) : albumId;
    if (parentId == null) {
      return;
    }

    final parent = await _albumService.get(parentId);
    if (parent == null || parent.ownerId != user.id) {
      return;
    }

    final companion = (await buildIndex()).companionOf(parentId);
    if (companion == null) {
      return;
    }

    _syncing = true;
    try {
      await syncMembership(parentId, companion.id);
    } finally {
      _syncing = false;
    }
  }

  Future<void> syncForFavoriteAssets(Iterable<String> assetIds) async {
    final parentIds = <String>{};
    for (final assetId in assetIds) {
      final albums = await _albumService.getAlbumsContainingAsset(assetId);
      parentIds.addAll(albums.map((album) => album.id));
    }

    for (final albumId in parentIds) {
      await syncParentIfPresent(albumId);
    }
  }

  Future<void> onParentRenamed(RemoteAlbum parent) async {
    final user = _currentUser();
    if (user == null || parent.ownerId != user.id) {
      return;
    }

    final index = await buildIndex();
    if (index.isCompanion(parent.id)) {
      return;
    }

    final companion = index.companionOf(parent.id);
    if (companion == null) {
      return;
    }

    final expectedName = naming.companionNameFromParent(parent.name);
    if (companion.name != expectedName) {
      await _albumService.updateAlbum(companion.id, name: expectedName);
    }
    await _rememberPair(parent.id, companion.id);
  }

  Future<void> applyNamingToExistingCompanions() async {
    await applyNamingToOwnedParents();
    await syncExisting();
  }

  /// Applies a naming-convention change. When [renameAlbums] is true, current
  /// albums lose the old marker and receive the new one.
  Future<void> applyNamingChange({
    required AlbumFavoritesNaming previous,
    required bool renameAlbums,
  }) async {
    if (renameAlbums) {
      await renameAlbumsForNamingChange(previous);
    }
    await syncExisting(renameCompanions: renameAlbums);
  }

  Future<void> renameAlbumsForNamingChange(AlbumFavoritesNaming previous) async {
    final user = _currentUser();
    if (user == null) {
      return;
    }

    final albums = await _albumService.getAll();
    final oldIndex = CompanionAlbumIndex.build(albums: albums, naming: previous, storedPairs: storedPairs);
    final renamed = <String, String>{};

    for (final album in albums) {
      if (album.ownerId != user.id) {
        continue;
      }

      final isCompanion =
          oldIndex.isCompanion(album.id) ||
          (!oldIndex.parentToCompanion.containsKey(album.id) &&
              previous.markTarget == AlbumFavoritesMarkTarget.favorites &&
              AlbumFavoritesRename.hasMarker(album.name, previous));
      final nextName = AlbumFavoritesRename.renamedName(
        currentName: album.name,
        isCompanion: isCompanion,
        oldNaming: previous,
        newNaming: naming,
      );
      if (nextName == album.name) {
        continue;
      }

      try {
        await _albumService.updateAlbum(album.id, name: nextName);
        renamed[album.name] = nextName;
        if (!isCompanion) {
          await _renameDescendants(oldTitle: album.name, newTitle: nextName, albums: albums, ownerId: user.id);
        }
      } catch (error, stack) {
        _logger.warning('Failed to rename album ${album.id} for the new favorites convention', error, stack);
      }
    }
  }

  Future<void> applyNamingToOwnedParents() async {
    final user = _currentUser();
    if (user == null) {
      return;
    }

    final albums = await _albumService.getAll();
    final index = CompanionAlbumIndex.build(albums: albums, naming: naming, storedPairs: storedPairs);

    for (final album in albums) {
      if (album.ownerId != user.id || index.isCompanion(album.id) || album.name.contains(SubalbumName.separator)) {
        continue;
      }

      final expectedName = naming.parentServerNameFromTyped(album.name);
      if (album.name == expectedName) {
        continue;
      }

      try {
        await _albumService.updateAlbum(album.id, name: expectedName);
        await _renameDescendants(oldTitle: album.name, newTitle: expectedName, albums: albums, ownerId: user.id);
      } catch (error, stack) {
        _logger.warning('Failed to apply favorites naming to album ${album.id}', error, stack);
      }
    }
  }

  Future<void> _renameDescendants({
    required String oldTitle,
    required String newTitle,
    required List<RemoteAlbum> albums,
    required String ownerId,
  }) async {
    for (final child in SubalbumName.descendants(oldTitle, albums)) {
      if (child.ownerId != ownerId) {
        continue;
      }

      await _albumService.updateAlbum(
        child.id,
        name: SubalbumName.rewrittenDescendantName(
          descendantName: child.name,
          oldParent: oldTitle,
          newParent: newTitle,
        ),
      );
    }
  }

  Future<void> deleteCompanionOf(String parentId) async {
    final index = await buildIndex();
    final companion = index.companionOf(parentId);
    if (companion == null) {
      await _forgetPair(parentId);
      return;
    }

    await _albumService.deleteAlbum(companion.id);
    await _forgetPair(parentId);
  }

  Future<void> syncMembership(String parentId, String companionId) async {
    final desired = (await _repository.getFavoriteAssetIds(parentId)).toSet();
    final current = {
      for (final asset in await _repository.getAssets(companionId))
        if (asset.deletedAt == null) asset.id,
    };

    final toAdd = desired.difference(current).toList();
    final toRemove = current.difference(desired).toList();

    if (toAdd.isNotEmpty) {
      await _albumService.addAssets(albumId: companionId, assetIds: toAdd);
    }
    if (toRemove.isNotEmpty) {
      await _albumService.removeAssets(albumId: companionId, assetIds: toRemove);
    }
  }

  Future<void> _rememberPair(String parentId, String companionId) async {
    final pairs = storedPairs;
    if (pairs[parentId] == companionId) {
      return;
    }
    pairs[parentId] = companionId;
    await savePairs(pairs);
  }

  Future<void> _forgetPair(String parentId) async {
    final pairs = storedPairs;
    if (!pairs.containsKey(parentId)) {
      return;
    }
    pairs.remove(parentId);
    await savePairs(pairs);
  }

  UserDto _requireOwner(RemoteAlbum parent) {
    final user = _currentUser();
    if (user == null || user.id != parent.ownerId) {
      throw StateError('Only the album owner can maintain a favorites companion album');
    }
    return user;
  }
}
