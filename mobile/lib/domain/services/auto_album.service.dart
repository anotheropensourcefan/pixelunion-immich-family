import 'package:immich_mobile/domain/models/album/album.model.dart';
import 'package:immich_mobile/domain/models/asset/base_asset.model.dart';
import 'package:immich_mobile/domain/models/person.model.dart';
import 'package:immich_mobile/domain/models/tag.model.dart';
import 'package:immich_mobile/domain/models/user.model.dart';
import 'package:immich_mobile/domain/services/remote_album.service.dart';
import 'package:immich_mobile/domain/services/search.service.dart';
import 'package:immich_mobile/domain/utils/album_hidden_description.dart';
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
  final Future<List<Person>> Function()? _loadPeople;
  final Future<List<Tag>> Function()? _loadTags;
  final _log = Logger('AutoAlbumService');

  AutoAlbumService(
    this._searchService,
    this._remoteAlbumService,
    this._persistence, {
    Future<List<Person>> Function()? loadPeople,
    Future<List<Tag>> Function()? loadTags,
  }) : _loadPeople = loadPeople,
       _loadTags = loadTags;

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
    bool keepManualAdds = true,
  }) async {
    final matchIds = await collectMatchIds(filter);
    final album = await _remoteAlbumService.createAlbum(title: name, owner: owner, assetIds: const []);
    await _writeFilter(album, filter);

    final next = records;
    next[album.id] = AutoAlbumRecord(
      albumId: album.id,
      filter: filter,
      keepManualAdds: true,
      autoAddedIds: matchIds,
      lastMatchIds: matchIds,
    );
    await _persistence.save(next);

    if (matchIds.isNotEmpty) {
      await _addInBatches(album.id, matchIds);
    }
    return (await _remoteAlbumService.get(album.id)) ?? album;
  }

  Future<void> replaceFilters(String albumId, SearchFilter filter) async {
    final album = await _remoteAlbumService.get(albumId);
    if (album == null) {
      return;
    }
    await _writeFilter(album, filter);
    final current = await _ensureRecord(album, filter);
    await _save(current.copyWith(filter: filter, keepManualAdds: true));
    await syncAlbum(albumId);
  }

  Future<void> setKeepManualAdds(String albumId, bool keepManualAdds) async {
    final current = records[albumId];
    if (current == null) {
      return;
    }

    await _save(current.copyWith(keepManualAdds: true));
    await syncAlbum(albumId);
  }

  Future<void> recordManualAdds(String albumId, Iterable<String> assetIds) async {
    final current = await _recordOrDiscover(albumId);
    if (current == null) {
      return;
    }

    final updated = recordManualAlbumAdd(
      addedIds: assetIds.toSet(),
      keepManualAdds: true,
      manualAddIds: current.manualAddIds,
      manualExcludeIds: current.manualExcludeIds,
      autoAddedIds: current.autoAddedIds,
    );
    await _save(
      current.copyWith(
        keepManualAdds: true,
        manualAddIds: updated.manualAddIds,
        manualExcludeIds: updated.manualExcludeIds,
        autoAddedIds: updated.autoAddedIds,
      ),
    );
  }

  Future<void> recordManualRemoves(String albumId, Iterable<String> assetIds) async {
    final current = await _recordOrDiscover(albumId);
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
        keepManualAdds: true,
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
    await discoverFromAlbums();
    for (final albumId in albumIds) {
      try {
        await syncAlbum(albumId);
      } catch (error, stack) {
        _log.warning('Failed to sync auto album $albumId', error, stack);
      }
    }
  }

  Future<void> discoverFromAlbums() async {
    final albums = await _remoteAlbumService.getAll();
    final next = records;
    var changed = false;

    for (final album in albums) {
      final options = AlbumHiddenDescription.parse(album.description);
      if (!options.hasAuto) {
        continue;
      }

      final filter = await _resolve(options.filter!);
      final current = next[album.id];
      if (current == null) {
        next[album.id] = AutoAlbumRecord(albumId: album.id, filter: filter, keepManualAdds: true);
        changed = true;
      } else if (current.filter != filter || !current.keepManualAdds) {
        next[album.id] = current.copyWith(filter: filter, keepManualAdds: true);
        changed = true;
      }
    }

    for (final entry in records.entries) {
      final album = albums.where((item) => item.id == entry.key).firstOrNull;
      if (album == null) {
        continue;
      }
      final options = AlbumHiddenDescription.parse(album.description);
      if (!options.hasAuto) {
        await _writeFilter(album, entry.value.filter, syncFolders: options.syncFolders);
      }
    }

    if (changed) {
      await _persistence.save(next);
    }
  }

  Future<void> syncAlbum(String albumId) async {
    var current = records[albumId];
    final album = await _remoteAlbumService.get(albumId);
    if (album == null) {
      await deleteRecord(albumId);
      return;
    }

    final options = AlbumHiddenDescription.parse(album.description);
    if (options.hasAuto) {
      current = await _ensureRecord(album, await _resolve(options.filter!));
    } else if (current != null) {
      await _writeFilter(album, current.filter, syncFolders: options.syncFolders);
    }

    current = records[albumId];
    if (current == null) {
      return;
    }

    final matchIds = await collectMatchIds(current.filter);
    final albumAssets = await _remoteAlbumService.getAssets(albumId);
    final albumAssetIds = {for (final asset in albumAssets) asset.id};
    final plan = planAutoAlbumMembership(
      matchIds: matchIds,
      albumAssetIds: albumAssetIds,
      keepManualAdds: true,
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
        keepManualAdds: true,
        autoAddedIds: {...current.autoAddedIds, ...plan.toAdd}.difference(plan.toRemove),
        lastMatchIds: matchIds,
      ),
    );
  }

  Future<void> clearFilters(String albumId) async {
    final album = await _remoteAlbumService.get(albumId);
    if (album != null) {
      final options = AlbumHiddenDescription.parse(album.description);
      await _remoteAlbumService.updateAlbum(
        albumId,
        description: AlbumHiddenDescription.write(
          visible: AlbumHiddenDescription.visible(album.description),
          options: options.copyWith(clearFilter: true),
        ),
      );
    }
    await deleteRecord(albumId);
  }

  Future<AutoAlbumRecord> _ensureRecord(RemoteAlbum album, SearchFilter filter) async {
    final current = records[album.id];
    final next = (current ?? AutoAlbumRecord(albumId: album.id, filter: filter)).copyWith(
      filter: filter,
      keepManualAdds: true,
    );
    await _save(next);
    return next;
  }

  Future<AutoAlbumRecord?> _recordOrDiscover(String albumId) async {
    final current = records[albumId];
    if (current != null) {
      return current;
    }
    final album = await _remoteAlbumService.get(albumId);
    if (album == null) {
      return null;
    }
    final options = AlbumHiddenDescription.parse(album.description);
    if (!options.hasAuto) {
      return null;
    }
    return _ensureRecord(album, await _resolve(options.filter!));
  }

  Future<void> _writeFilter(RemoteAlbum album, SearchFilter filter, {List<String>? syncFolders}) async {
    final options = AlbumHiddenDescription.parse(album.description);
    await _remoteAlbumService.updateAlbum(
      album.id,
      description: AlbumHiddenDescription.write(
        visible: AlbumHiddenDescription.visible(album.description),
        options: AlbumHiddenOptions(syncFolders: syncFolders ?? options.syncFolders, filter: filter),
      ),
    );
  }

  Future<SearchFilter> _resolve(SearchFilter filter) async {
    final people = _loadPeople == null ? const <Person>[] : await _loadPeople();
    final tags = _loadTags == null ? const <Tag>[] : await _loadTags();
    final albums = await _remoteAlbumService.getAll();
    return AlbumHiddenDescription.resolveFilter(filter, people: people, albums: albums, tags: tags);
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
