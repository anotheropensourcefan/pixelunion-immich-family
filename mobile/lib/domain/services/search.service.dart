import 'package:immich_mobile/domain/models/album/album.model.dart';
import 'package:immich_mobile/domain/models/asset/base_asset.model.dart';
import 'package:immich_mobile/domain/models/search_result.model.dart';
import 'package:immich_mobile/extensions/asset_extensions.dart';
import 'package:immich_mobile/infrastructure/repositories/search_api.repository.dart';
import 'package:immich_mobile/models/search/search_filter.model.dart';
import 'package:logging/logging.dart';

typedef LoadSearchAccessAlbumIds =
    Future<List<String>> Function({
      required String currentUserId,
      required bool sharedWithMe,
      String? sharedWithUserId,
      AlbumUserRole? iAmRole,
    });

typedef LoadSearchAccessAssets = Future<List<BaseAsset>> Function(List<String> albumIds, {required bool archive});

class SearchService {
  final _log = Logger("SearchService");
  final SearchApiRepository _searchApiRepository;
  final LoadSearchAccessAlbumIds? _loadAccessAlbumIds;
  final LoadSearchAccessAssets? _loadAccessAssets;
  final String? Function()? _currentUserId;

  SearchService(this._searchApiRepository, {this._loadAccessAlbumIds, this._loadAccessAssets, this._currentUserId});

  Future<SearchResult?> search(SearchFilter filter, String pageToken) async {
    try {
      return await searchOrThrow(filter, pageToken);
    } catch (error, stackTrace) {
      _log.severe("Failed to search for assets", error, stackTrace);
    }
    return null;
  }

  /// Same Search as [search], but API and access-filter failures are rethrown.
  /// Auto-album sync uses this so a failed Search cannot look like "no matches".
  Future<SearchResult?> searchOrThrow(SearchFilter filter, String pageToken) async {
    var effective = filter;
    if (filter.hasAlbumAccessFilter) {
      final resolved = await _resolveAccessFilter(filter, pageToken);
      if (resolved == null) {
        return const SearchResult(assets: [], nextPage: null);
      }
      if (resolved.localResult != null) {
        return resolved.localResult;
      }
      effective = resolved.filter;
    }

    final response = await _searchApiRepository.search(effective, pageToken);

    if (response == null) {
      throw StateError('Search returned no response');
    }
    if (response.assets.items.isEmpty) {
      return null;
    }

    final isSmart =
        (effective.context != null && effective.context!.isNotEmpty) ||
        (effective.assetId != null && effective.assetId!.isNotEmpty);
    final nextPage = isSmart && effective.requiresStructuredFilter
        ? null
        : (response.assets.nextCursor ?? response.assets.nextPage);

    return SearchResult(assets: response.assets.items.map((e) => e.toDto()).toList(), nextPage: nextPage);
  }

  Future<({SearchFilter filter, SearchResult? localResult})?> _resolveAccessFilter(
    SearchFilter filter,
    String pageToken,
  ) async {
    final userId = _currentUserId?.call();
    final loadAlbumIds = _loadAccessAlbumIds;
    if (userId == null || loadAlbumIds == null) {
      return null;
    }

    List<String>? included;
    final excluded = <String>{};

    Future<List<String>> loadShared() {
      return loadAlbumIds(
        currentUserId: userId,
        sharedWithMe: filter.sharedWithMe,
        sharedWithUserId: filter.sharedWithUserId,
      );
    }

    Future<List<String>> loadIAm() {
      return loadAlbumIds(currentUserId: userId, sharedWithMe: false, iAmRole: filter.iAmRole);
    }

    if (filter.hasSharedWithFilter) {
      final albumIds = await loadShared();
      if (filter.sharedWithMode == SearchMatchMode.exclude) {
        excluded.addAll(albumIds);
      } else {
        included = albumIds;
      }
    }

    if (filter.hasIAmFilter) {
      final albumIds = await loadIAm();
      if (filter.iAmMode == SearchMatchMode.exclude) {
        excluded.addAll(albumIds);
      } else if (included == null) {
        included = albumIds;
      } else {
        included = included.toSet().intersection(albumIds.toSet()).toList();
      }
    }

    if (included != null && included.isEmpty) {
      return null;
    }

    final includeOnly = included != null && excluded.isEmpty && !filter.hasAccessExclude;
    if (includeOnly && filter.isAlbumAccessOnly && _loadAccessAssets != null) {
      if (pageToken.isNotEmpty) {
        return (filter: filter, localResult: const SearchResult(assets: [], nextPage: null));
      }

      final assets = await _loadAccessAssets(included, archive: filter.isArchive);
      return (filter: filter, localResult: SearchResult(assets: assets, nextPage: null));
    }

    return (
      filter: filter.copyWith(
        resolvedAccessAlbumIds: included ?? const <String>[],
        resolvedExcludedAccessAlbumIds: excluded.toList(),
      ),
      localResult: null,
    );
  }
}
