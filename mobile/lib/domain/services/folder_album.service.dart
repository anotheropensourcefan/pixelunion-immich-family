import 'dart:async';

import 'package:immich_mobile/constants/constants.dart';
import 'package:immich_mobile/domain/models/album/album.model.dart';
import 'package:immich_mobile/domain/models/album/local_album.model.dart';
import 'package:immich_mobile/domain/models/asset/base_asset.model.dart';
import 'package:immich_mobile/domain/models/user.model.dart';
import 'package:immich_mobile/domain/services/remote_album.service.dart';
import 'package:immich_mobile/domain/services/sync_linked_album.service.dart';
import 'package:immich_mobile/infrastructure/repositories/local_album.repository.dart';
import 'package:immich_mobile/infrastructure/repositories/local_asset.repository.dart';
import 'package:immich_mobile/platform/native_sync_api.g.dart';
import 'package:immich_mobile/services/foreground_upload.service.dart';
import 'package:logging/logging.dart';

enum FolderAlbumPhase { hashing, creating, uploading }

class FolderAlbumCancelled implements Exception {
  const FolderAlbumCancelled();
}

class FolderAlbumResult {
  final RemoteAlbum album;
  final int addedCount;
  final int localAssetCount;

  const FolderAlbumResult({required this.album, required this.addedCount, required this.localAssetCount});
}

/// Creates a remote album from a device folder / local album.
///
/// Reuses [SyncLinkedAlbumService] linking without requiring backup selection
/// or the global `syncAlbums` setting.
class FolderAlbumService {
  final LocalAlbumRepository _localAlbumRepository;
  final LocalAssetRepository _localAssetRepository;
  final SyncLinkedAlbumService _syncLinkedAlbumService;
  final RemoteAlbumService _remoteAlbumService;
  final NativeSyncApi _nativeSyncApi;
  final _log = Logger('FolderAlbumService');

  FolderAlbumService(
    this._localAlbumRepository,
    this._localAssetRepository,
    this._syncLinkedAlbumService,
    this._remoteAlbumService,
    this._nativeSyncApi,
  );

  Future<FolderAlbumResult> createFromLocalFolder({
    required LocalAlbum localAlbum,
    required UserDto owner,
    String? albumName,
    String? targetAlbumId,
    Completer<void>? cancelToken,
    UploadCallbacks uploadCallbacks = const UploadCallbacks(),
    void Function(FolderAlbumPhase phase)? onPhase,
  }) async {
    onPhase?.call(FolderAlbumPhase.hashing);
    await _hashAlbumAssets(localAlbum, cancelToken: cancelToken);

    if (cancelToken?.isCompleted ?? false) {
      throw const FolderAlbumCancelled();
    }

    onPhase?.call(FolderAlbumPhase.creating);
    final currentAlbum = await _localAlbumRepository.getById(localAlbum.id) ?? localAlbum;
    final previousLinkedId = currentAlbum.linkedRemoteAlbumId;
    final name = (albumName ?? currentAlbum.name).trim();
    if (targetAlbumId == null && name.isEmpty) {
      throw ArgumentError('Album name cannot be empty');
    }

    final remoteAlbum = await _syncLinkedAlbumService.ensureLinkedRemoteAlbum(
      currentAlbum,
      owner,
      albumName: name.isEmpty ? currentAlbum.name : name,
      targetAlbumId: targetAlbumId,
    );
    final assets = await _localAlbumRepository.getAssetsWithRemoteIds(currentAlbum.id, owner.id);

    if (previousLinkedId != null && previousLinkedId != remoteAlbum.id) {
      await _moveFolderAssets(fromAlbumId: previousLinkedId, toAlbumId: remoteAlbum.id, assets: assets);
    }

    if (assets.isEmpty) {
      return FolderAlbumResult(album: remoteAlbum, addedCount: 0, localAssetCount: 0);
    }

    if (cancelToken?.isCompleted ?? false) {
      throw const FolderAlbumCancelled();
    }

    onPhase?.call(FolderAlbumPhase.uploading);
    final addedCount = await _remoteAlbumService.addAssetsToAlbum(
      albumId: remoteAlbum.id,
      uploader: owner,
      candidates: RemoteAlbumService.categorizeCandidates(assets),
      uploadCallbacks: uploadCallbacks,
      cancelToken: cancelToken,
    );

    if (cancelToken?.isCompleted ?? false) {
      throw const FolderAlbumCancelled();
    }

    final refreshed = await _remoteAlbumService.get(remoteAlbum.id) ?? remoteAlbum;
    return FolderAlbumResult(album: refreshed, addedCount: addedCount, localAssetCount: assets.length);
  }

  Future<void> _moveFolderAssets({
    required String fromAlbumId,
    required String toAlbumId,
    required List<LocalAsset> assets,
  }) async {
    final remoteIds = [
      for (final asset in assets)
        if (asset.remoteId != null) asset.remoteId!,
    ];
    if (remoteIds.isEmpty) {
      return;
    }

    await _remoteAlbumService.addAssets(albumId: toAlbumId, assetIds: remoteIds);
    await _remoteAlbumService.removeAssets(albumId: fromAlbumId, assetIds: remoteIds);
  }

  Future<void> _hashAlbumAssets(LocalAlbum album, {Completer<void>? cancelToken}) async {
    try {
      final assetsToHash = await _localAlbumRepository.getAssetsToHash(album.id);
      if (assetsToHash.isEmpty) {
        return;
      }

      for (var offset = 0; offset < assetsToHash.length; offset += kBatchHashFileLimit) {
        if (cancelToken?.isCompleted ?? false) {
          throw const FolderAlbumCancelled();
        }

        final end = offset + kBatchHashFileLimit > assetsToHash.length
            ? assetsToHash.length
            : offset + kBatchHashFileLimit;
        final batch = assetsToHash.sublist(offset, end);
        await _hashBatch(batch);
      }
    } on FolderAlbumCancelled {
      rethrow;
    } catch (error, stackTrace) {
      _log.warning('Failed to hash assets for local album ${album.name}', error, stackTrace);
    }
  }

  Future<void> _hashBatch(List<LocalAsset> batch) async {
    final hashResults = await _nativeSyncApi.hashAssets(
      batch.map((asset) => asset.id).toList(growable: false),
      allowNetworkAccess: true,
    );

    final hashed = <String, String>{};
    for (final hashResult in hashResults) {
      final hash = hashResult.hash;
      if (hash != null) {
        hashed[hashResult.assetId] = hash;
      } else {
        _log.warning('Failed to hash asset ${hashResult.assetId}: ${hashResult.error ?? "unknown"}');
      }
    }

    await _localAssetRepository.updateHashes(hashed);
  }
}
