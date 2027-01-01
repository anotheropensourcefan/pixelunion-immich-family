import 'dart:async';

import 'package:immich_mobile/domain/models/album/album.model.dart';
import 'package:immich_mobile/domain/models/album/local_album.model.dart';
import 'package:immich_mobile/domain/models/user.model.dart';
import 'package:immich_mobile/domain/services/folder_album.service.dart';
import 'package:immich_mobile/domain/services/remote_album.service.dart';
import 'package:immich_mobile/domain/utils/album_hidden_description.dart';
import 'package:immich_mobile/infrastructure/repositories/local_album.repository.dart';
import 'package:logging/logging.dart';

/// Keeps album membership in sync with one or more local folders.
class AlbumFolderSyncService {
  final RemoteAlbumService _remoteAlbumService;
  final LocalAlbumRepository _localAlbumRepository;
  final FolderAlbumService _folderAlbumService;
  final UserDto? Function() _currentUser;
  final _log = Logger('AlbumFolderSyncService');

  AlbumFolderSyncService(
    this._remoteAlbumService,
    this._localAlbumRepository,
    this._folderAlbumService,
    this._currentUser,
  );

  AlbumHiddenOptions optionsOf(RemoteAlbum album) => AlbumHiddenDescription.parse(album.description);

  Future<void> setSyncFolders(RemoteAlbum album, List<String> folderNames) async {
    final unique = <String>[];
    for (final name in folderNames) {
      final trimmed = name.trim();
      if (trimmed.isNotEmpty && !unique.contains(trimmed)) {
        unique.add(trimmed);
      }
    }

    final options = AlbumHiddenDescription.parse(album.description);
    final updated = await _remoteAlbumService.updateAlbum(
      album.id,
      description: AlbumHiddenDescription.write(
        visible: AlbumHiddenDescription.visible(album.description),
        options: options.copyWith(syncFolders: unique),
      ),
    );

    await _relinkFolders(updated, unique);
    await syncAlbum(updated.id);
  }

  Future<void> attachFolder(RemoteAlbum album, String folderName) async {
    final options = AlbumHiddenDescription.parse(album.description);
    if (options.syncFolders.contains(folderName)) {
      await _relinkFolders(album, options.syncFolders);
      return;
    }
    await setSyncFolders(album, [...options.syncFolders, folderName]);
  }

  Future<void> syncAll() async {
    final user = _currentUser();
    if (user == null) {
      return;
    }

    final albums = await _remoteAlbumService.getAll();
    for (final album in albums) {
      if (album.ownerId != user.id) {
        continue;
      }
      if (!AlbumHiddenDescription.parse(album.description).hasSync) {
        continue;
      }
      try {
        await syncAlbum(album.id);
      } catch (error, stack) {
        _log.warning('Failed to sync local folders for album ${album.id}', error, stack);
      }
    }
  }

  Future<void> syncAlbum(String albumId, {Completer<void>? cancelToken}) async {
    final user = _currentUser();
    final album = await _remoteAlbumService.get(albumId);
    if (user == null || album == null) {
      return;
    }

    final folders = AlbumHiddenDescription.parse(album.description).syncFolders;
    if (folders.isEmpty) {
      return;
    }

    final localAlbums = await _localAlbumRepository.getAll();
    for (final folderName in folders) {
      for (final localAlbum in localAlbums.where((item) => item.name == folderName)) {
        await _folderAlbumService.createFromLocalFolder(
          localAlbum: localAlbum,
          owner: user,
          targetAlbumId: album.id,
          cancelToken: cancelToken,
        );
      }
    }
  }

  Future<void> _relinkFolders(RemoteAlbum album, List<String> folderNames) async {
    final localAlbums = await _localAlbumRepository.getAll();
    final selected = folderNames.toSet();

    for (final localAlbum in localAlbums) {
      if (selected.contains(localAlbum.name)) {
        if (localAlbum.linkedRemoteAlbumId != album.id) {
          await _dropFolderFromPreviousAlbum(localAlbum);
          await _localAlbumRepository.linkRemoteAlbum(localAlbum.id, album.id);
        }
        continue;
      }

      if (localAlbum.linkedRemoteAlbumId == album.id) {
        await _localAlbumRepository.unlinkRemoteAlbum(localAlbum.id);
      }
    }
  }

  Future<void> _dropFolderFromPreviousAlbum(LocalAlbum localAlbum) async {
    final previousId = localAlbum.linkedRemoteAlbumId;
    if (previousId == null) {
      return;
    }

    final previous = await _remoteAlbumService.get(previousId);
    if (previous == null) {
      return;
    }

    final options = AlbumHiddenDescription.parse(previous.description);
    if (!options.syncFolders.contains(localAlbum.name)) {
      return;
    }

    await _remoteAlbumService.updateAlbum(
      previous.id,
      description: AlbumHiddenDescription.write(
        visible: AlbumHiddenDescription.visible(previous.description),
        options: options.copyWith(
          syncFolders: [
            for (final name in options.syncFolders)
              if (name != localAlbum.name) name,
          ],
        ),
      ),
    );
  }
}
