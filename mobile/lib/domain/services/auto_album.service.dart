import 'package:immich_mobile/domain/models/album/album.model.dart';
import 'package:immich_mobile/domain/models/asset/base_asset.model.dart';
import 'package:immich_mobile/domain/models/user.model.dart';
import 'package:immich_mobile/domain/services/remote_album.service.dart';
import 'package:immich_mobile/domain/services/search.service.dart';
import 'package:immich_mobile/infrastructure/repositories/auto_album.repository.dart';
import 'package:immich_mobile/models/auto_album/auto_album.model.dart';
import 'package:immich_mobile/models/search/search_filter.model.dart';
import 'package:immich_mobile/utils/auto_album_membership.dart';
import 'package:logging/logging.dart';

class AutoAlbumService {
  static const _batchSize = 500;

  final SearchService _searchService;
  final RemoteAlbumService _remoteAlbumService;
  final AutoAlbumPersistence _persistence;
  final _log = Logger('AutoAlbumService');

  AutoAlbumService(this._searchService, this._remoteAlbumService, this._persistence);

  Map<String, AutoAlbumRecord> get records => _persistence.load();

  AutoAlbumRecord? recordFor(String albumId) => records[albumId];

  bool isAutoAlbum(String albumId) => records.containsKey(albumId);

  Set<String> get albumIds => records.keys.toSet();

  Future<Set<String>> collectMatchIds(SearchFilter filter) async {
    final ids = <String>{};
    var page = '';

    while (true) {
      final result = await _searchService.searchOrThrow(filter, page);
      if (result == null) {
        break;
      }

      for (final asset in result.assets) {
        final remoteId = asset.remoteId ?? (asset is RemoteAsset ? asset.id : null);
        if (remoteId != null) {
          ids.add(remoteId);
        }
      }

      final nextPage = result.nextPage;
      if (nextPage == null || nextPage.isEmpty || nextPage == page) {
        break;
      }
      page = nextPage;
    }

    return ids;
  }

  Future<RemoteAlbum> create({
    required String name,
    required UserDto owner,
    required SearchFilter filter,
    required bool keepManualAdds,
  }) async {
    final matchIds = await collectMatchIds(filter);
    final album = await _remoteAlbumService.createAlbum(title: name, owner: owner, assetIds: const []);

    final next = records;
    next[album.id] = AutoAlbumRecord(
      albumId: album.id,
      filter: filter,
      keepManualAdds: keepManualAdds,
      autoAddedIds: matchIds,
      lastMatchIds: matchIds,
    );
    await _persistence.save(next);

    if (matchIds.isNotEmpty) {
      await _addInBatches(album.id, matchIds);
    }
    return album;
  }

  Future<void> replaceFilters(String albumId, SearchFilter filter) async {
    final current = records[albumId];
    if (current == null) {
      return;
    }
    await _save(current.copyWith(filter: filter));
    await syncAlbum(albumId);
  }

  Future<void> setKeepManualAdds(String albumId, bool keepManualAdds) async {
    final current = records[albumId];
    if (current == null) {
      return;
    }

    final next = keepManualAdds
        ? current.copyWith(keepManualAdds: true)
        : current.copyWith(keepManualAdds: false, manualAddIds: {});
    await _save(next);
    await syncAlbum(albumId);
  }

  Future<void> recordManualAdds(String albumId, Iterable<String> assetIds) async {
    final current = records[albumId];
    if (current == null) {
      return;
    }

    final updated = recordManualAlbumAdd(
      addedIds: assetIds.toSet(),
      keepManualAdds: current.keepManualAdds,
      manualAddIds: current.manualAddIds,
      manualExcludeIds: current.manualExcludeIds,
      autoAddedIds: current.autoAddedIds,
    );
    await _save(
      current.copyWith(
        manualAddIds: updated.manualAddIds,
        manualExcludeIds: updated.manualExcludeIds,
        autoAddedIds: updated.autoAddedIds,
      ),
    );
  }

  Future<void> recordManualRemoves(String albumId, Iterable<String> assetIds) async {
    final current = records[albumId];
    if (current == null) {
      return;
    }

    final updated = recordManualAlbumRemove(
      removedIds: assetIds.toSet(),
      lastMatchIds: current.lastMatchIds,
      manualAddIds: current.manualAddIds,
      manualExcludeIds: current.manualExcludeIds,
      autoAddedIds: current.autoAddedIds,
    );
    await _save(
      current.copyWith(
        manualAddIds: updated.manualAddIds,
        manualExcludeIds: updated.manualExcludeIds,
        autoAddedIds: updated.autoAddedIds,
      ),
    );
  }

  Future<void> deleteRecord(String albumId) async {
    final next = records..remove(albumId);
    await _persistence.save(next);
  }

  Future<void> syncAll() async {
    for (final albumId in albumIds) {
      try {
        await syncAlbum(albumId);
      } catch (error, stack) {
        _log.warning('Failed to sync auto album $albumId', error, stack);
      }
    }
  }

  Future<void> syncAlbum(String albumId) async {
    final current = records[albumId];
    if (current == null) {
      return;
    }

    final album = await _remoteAlbumService.get(albumId);
    if (album == null) {
      await deleteRecord(albumId);
      return;
    }

    final matchIds = await collectMatchIds(current.filter);
    final albumAssets = await _remoteAlbumService.getAssets(albumId);
    final albumAssetIds = {for (final asset in albumAssets) asset.id};
    final plan = planAutoAlbumMembership(
      matchIds: matchIds,
      albumAssetIds: albumAssetIds,
      keepManualAdds: current.keepManualAdds,
      manualAddIds: current.manualAddIds,
      manualExcludeIds: current.manualExcludeIds,
      autoAddedIds: current.autoAddedIds,
    );

    if (plan.toAdd.isNotEmpty) {
      await _addInBatches(albumId, plan.toAdd);
    }
    if (plan.toRemove.isNotEmpty) {
      await _removeInBatches(albumId, plan.toRemove);
    }

    await _save(
      current.copyWith(
        autoAddedIds: {...current.autoAddedIds, ...plan.toAdd}.difference(plan.toRemove),
        lastMatchIds: matchIds,
      ),
    );
  }

  Future<void> _save(AutoAlbumRecord record) async {
    final next = records;
    next[record.albumId] = record;
    await _persistence.save(next);
  }

  Future<void> _addInBatches(String albumId, Set<String> assetIds) async {
    final ids = assetIds.toList();
    for (var i = 0; i < ids.length; i += _batchSize) {
      final end = i + _batchSize > ids.length ? ids.length : i + _batchSize;
      await _remoteAlbumService.addAssets(albumId: albumId, assetIds: ids.sublist(i, end));
    }
  }

  Future<void> _removeInBatches(String albumId, Set<String> assetIds) async {
    final ids = assetIds.toList();
    for (var i = 0; i < ids.length; i += _batchSize) {
      final end = i + _batchSize > ids.length ? ids.length : i + _batchSize;
      await _remoteAlbumService.removeAssets(albumId: albumId, assetIds: ids.sublist(i, end));
    }
  }
}
