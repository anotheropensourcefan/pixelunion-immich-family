import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:immich_mobile/domain/models/album/album.model.dart';
import 'package:immich_mobile/infrastructure/repositories/settings.repository.dart';
import 'package:immich_mobile/models/auto_album/auto_album.model.dart';
import 'package:immich_mobile/models/search/search_filter.model.dart';
import 'package:immich_mobile/providers/infrastructure/album.provider.dart';
import 'package:immich_mobile/providers/infrastructure/auto_album_service.provider.dart';
import 'package:immich_mobile/providers/user.provider.dart';
import 'package:immich_mobile/utils/auto_album_membership.dart';

export 'package:immich_mobile/providers/infrastructure/auto_album_service.provider.dart';

class AutoAlbumNotifier extends Notifier<Map<String, AutoAlbumRecord>> {
  Map<String, AutoAlbumRecord> _load() {
    try {
      return ref.read(autoAlbumPersistenceProvider).load();
    } catch (_) {
      return {};
    }
  }

  @override
  Map<String, AutoAlbumRecord> build() => _load();

  void reload() {
    state = _load();
  }

  AutoAlbumRecord? recordFor(String albumId) => state[albumId];

  bool isAutoAlbum(String albumId) => state.containsKey(albumId);

  Future<RemoteAlbum> create({required String name, required SearchFilter filter, required bool keepManualAdds}) async {
    final owner = ref.read(currentUserProvider);
    if (owner == null) {
      throw StateError('User not logged in');
    }

    final album = await ref
        .read(autoAlbumServiceProvider)
        .create(
          name: SettingsRepository.instance.appConfig.album.favoritesNaming.parentServerNameFromTyped(name),
          owner: owner,
          filter: filter,
          keepManualAdds: keepManualAdds,
        );
    await ref.read(remoteAlbumProvider.notifier).refresh();
    reload();
    return album;
  }

  Future<void> replaceFilters(String albumId, SearchFilter filter) async {
    await ref.read(autoAlbumServiceProvider).replaceFilters(albumId, filter);
    await ref.read(remoteAlbumProvider.notifier).refresh();
    reload();
  }

  Future<void> setKeepManualAdds(String albumId, bool keepManualAdds) async {
    await ref.read(autoAlbumServiceProvider).setKeepManualAdds(albumId, keepManualAdds);
    await ref.read(remoteAlbumProvider.notifier).refresh();
    reload();
  }

  Future<void> recordManualAdds(String albumId, Iterable<String> assetIds) async {
    try {
      final persistence = ref.read(autoAlbumPersistenceProvider);
      final records = persistence.load();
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
      records[albumId] = current.copyWith(
        manualAddIds: updated.manualAddIds,
        manualExcludeIds: updated.manualExcludeIds,
        autoAddedIds: updated.autoAddedIds,
      );
      await persistence.save(records);
      reload();
    } catch (_) {
      // Local extras are best-effort; album membership already changed on the server.
    }
  }

  Future<void> recordManualRemoves(String albumId, Iterable<String> assetIds) async {
    try {
      final persistence = ref.read(autoAlbumPersistenceProvider);
      final records = persistence.load();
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
      records[albumId] = current.copyWith(
        manualAddIds: updated.manualAddIds,
        manualExcludeIds: updated.manualExcludeIds,
        autoAddedIds: updated.autoAddedIds,
      );
      await persistence.save(records);
      reload();
    } catch (_) {
      // Local extras are best-effort; album membership already changed on the server.
    }
  }

  Future<void> deleteRecord(String albumId) async {
    try {
      final persistence = ref.read(autoAlbumPersistenceProvider);
      final records = persistence.load()..remove(albumId);
      await persistence.save(records);
      reload();
    } catch (_) {}
  }

  Future<void> syncAll() async {
    await ref.read(autoAlbumServiceProvider).syncAll();
    await ref.read(remoteAlbumProvider.notifier).refresh();
    reload();
  }

  Future<void> syncAlbum(String albumId) async {
    try {
      await ref.read(autoAlbumServiceProvider).syncAlbum(albumId);
      await ref.read(remoteAlbumProvider.notifier).refresh();
      reload();
    } catch (_) {
      // Keep the current album membership if the saved Search cannot run.
    }
  }
}

final autoAlbumProvider = NotifierProvider<AutoAlbumNotifier, Map<String, AutoAlbumRecord>>(AutoAlbumNotifier.new);

class AutoAlbumEditNotifier extends Notifier<String?> {
  @override
  String? build() => null;

  void start(String albumId) {
    state = albumId;
  }

  void clear() {
    state = null;
  }
}

final autoAlbumEditProvider = NotifierProvider<AutoAlbumEditNotifier, String?>(AutoAlbumEditNotifier.new);

final currentSearchFilterProvider = NotifierProvider<CurrentSearchFilterNotifier, SearchFilter?>(
  CurrentSearchFilterNotifier.new,
);

class CurrentSearchFilterNotifier extends Notifier<SearchFilter?> {
  @override
  SearchFilter? build() => null;

  void setFilter(SearchFilter? filter) {
    state = filter;
  }
}

/// Starts a local watcher that re-runs saved Searches when the family app can run.
class AutoAlbumSyncWatcher extends Notifier<int> {
  var _started = false;

  @override
  int build() => 0;

  Future<void> ensureStarted() async {
    if (_started) {
      return;
    }
    _started = true;
    await syncNow();
  }

  Future<void> syncNow() async {
    try {
      await ref.read(autoAlbumProvider.notifier).syncAll();
    } catch (_) {
      // Membership updates when this client can reach the server.
    }
    state = state + 1;
  }
}

final autoAlbumSyncWatcherProvider = NotifierProvider<AutoAlbumSyncWatcher, int>(AutoAlbumSyncWatcher.new);
