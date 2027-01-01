// ignore_for_file: use-ref-and-state-synchronously

import 'dart:async';

import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:immich_mobile/domain/models/album/album.model.dart';
import 'package:immich_mobile/domain/models/album/local_album.model.dart';
import 'package:immich_mobile/domain/models/user.model.dart';
import 'package:immich_mobile/domain/services/folder_album.service.dart';
import 'package:immich_mobile/generated/translations.g.dart';
import 'package:immich_mobile/providers/backup/asset_upload_progress.provider.dart';
import 'package:immich_mobile/providers/infrastructure/album.provider.dart';
import 'package:immich_mobile/providers/infrastructure/album_folder_sync.provider.dart';
import 'package:immich_mobile/providers/infrastructure/folder_album.provider.dart';
import 'package:immich_mobile/providers/infrastructure/toast.provider.dart';
import 'package:immich_mobile/services/foreground_upload.service.dart';
import 'package:immich_mobile/utils/error_handler.dart';

class FolderAlbumJobState {
  final bool isRunning;
  final FolderAlbumPhase? phase;
  final String? albumName;
  final RemoteAlbum? completedAlbum;

  const FolderAlbumJobState({this.isRunning = false, this.phase, this.albumName, this.completedAlbum});
}

/// Runs folder-to-album hashing, album creation, and upload outside the page
/// so the rest of the app stays usable.
class FolderAlbumJobNotifier extends Notifier<FolderAlbumJobState> {
  Completer<void>? _cancelToken;

  @override
  FolderAlbumJobState build() => const FolderAlbumJobState();

  Future<void> start({
    required LocalAlbum localAlbum,
    required UserDto owner,
    String? albumName,
    String? targetAlbumId,
  }) async {
    if (state.isRunning) {
      return;
    }

    final displayName = (albumName ?? localAlbum.name).trim();
    final token = Completer<void>();
    _cancelToken = token;
    ref.read(manualUploadCancelTokenProvider.notifier).state = token;
    state = FolderAlbumJobState(isRunning: true, phase: FolderAlbumPhase.hashing, albumName: displayName);

    final progress = ref.read(assetUploadProgressProvider.notifier);
    final toast = ref.read(toastServiceProvider);
    final translations = StaticTranslations.instance;
    RemoteAlbum? completedAlbum;

    try {
      final result = await ref
          .read(folderAlbumServiceProvider)
          .createFromLocalFolder(
            localAlbum: localAlbum,
            owner: owner,
            albumName: albumName,
            targetAlbumId: targetAlbumId,
            cancelToken: token,
            onPhase: (next) {
              if (state.isRunning) {
                state = FolderAlbumJobState(isRunning: true, phase: next, albumName: displayName);
              }
            },
            uploadCallbacks: UploadCallbacks(
              onProgress: (id, _, bytes, total) {
                progress.setProgress(id, total > 0 ? bytes / total : 0.0);
              },
              onSuccess: (id, _) => progress.remove(id),
              onError: (id, _) => progress.setError(id),
            ),
          );

      try {
        await ref.read(albumFolderSyncServiceProvider).attachFolder(result.album, localAlbum.name);
        await ref.read(remoteAlbumProvider.notifier).refresh();
      } catch (_) {
        // The album was created even if the list refresh fails.
      }

      completedAlbum = result.album;
    } on FolderAlbumCancelled {
      toast.error(translations.folder_album_cancelled);
    } catch (error, stack) {
      handleError(error, stack: stack, description: 'Failed to create album from local folder');
      toast.error(translations.folder_album_failed);
    } finally {
      if (_cancelToken == token) {
        _cancelToken = null;
      }
      if (ref.read(manualUploadCancelTokenProvider) == token) {
        ref.read(manualUploadCancelTokenProvider.notifier).state = null;
      }
      state = FolderAlbumJobState(completedAlbum: completedAlbum);
      progress.clear();
    }
  }

  void cancel() {
    final token = _cancelToken;
    if (token != null && !token.isCompleted) {
      token.complete();
    }
  }

  void acknowledgeCompletion() {
    if (state.completedAlbum != null) {
      state = const FolderAlbumJobState();
    }
  }
}

final folderAlbumJobProvider = NotifierProvider<FolderAlbumJobNotifier, FolderAlbumJobState>(
  FolderAlbumJobNotifier.new,
);
