import 'dart:async';

import 'package:flutter/material.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:immich_mobile/domain/services/folder_album.service.dart';
import 'package:immich_mobile/extensions/build_context_extensions.dart';
import 'package:immich_mobile/generated/translations.g.dart';
import 'package:immich_mobile/providers/backup/asset_upload_progress.provider.dart';
import 'package:immich_mobile/providers/infrastructure/folder_album_job.provider.dart';
import 'package:immich_mobile/providers/infrastructure/toast.provider.dart';
import 'package:immich_mobile/routing/router.dart';
import 'package:immich_mobile/services/toast.service.dart';

/// Non-blocking progress card for a folder-to-album job.
class FolderAlbumProgressBanner extends ConsumerWidget {
  const FolderAlbumProgressBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.listen(folderAlbumJobProvider, (previous, next) {
      final album = next.completedAlbum;
      if (album == null || previous?.completedAlbum?.id == album.id) {
        return;
      }

      unawaited(
        Future.sync(
          () => ref
              .read(toastServiceProvider)
              .success(
                context.t.folder_album_success(name: album.name),
                toast: ToastOption(
                  timeout: const Duration(seconds: 8),
                  actionLabel: context.t.view_album,
                  onAction: () {
                    unawaited(ref.read(appRouterProvider).push(RemoteAlbumRoute(album: album)));
                  },
                ),
              ),
        ),
      );
      ref.read(folderAlbumJobProvider.notifier).acknowledgeCompletion();
    });

    final job = ref.watch(folderAlbumJobProvider);
    if (!job.isRunning) {
      return const SizedBox.shrink();
    }

    final uploadProgress = ref.watch(assetUploadProgressProvider);
    final progressValues = uploadProgress.values.where((value) => value >= 0).toList(growable: false);
    final overallProgress = progressValues.isEmpty
        ? null
        : progressValues.reduce((a, b) => a + b) / progressValues.length;
    final showUploadProgress = job.phase == FolderAlbumPhase.uploading && overallProgress != null;

    return Align(
      alignment: Alignment.topCenter,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
          child: Material(
            elevation: 3,
            color: context.colorScheme.surfaceContainerHigh,
            borderRadius: const BorderRadius.all(Radius.circular(12)),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 8, 10),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          value: showUploadProgress ? overallProgress : null,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          _bannerLabel(context, job),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: context.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w500),
                        ),
                      ),
                      TextButton(
                        onPressed: () => ref.read(folderAlbumJobProvider.notifier).cancel(),
                        child: Text(context.t.cancel),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  LinearProgressIndicator(value: showUploadProgress ? overallProgress : null),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

String _bannerLabel(BuildContext context, FolderAlbumJobState job) {
  final phase = switch (job.phase) {
    FolderAlbumPhase.hashing => context.t.folder_album_hashing,
    FolderAlbumPhase.creating => context.t.folder_album_creating,
    FolderAlbumPhase.uploading => context.t.folder_album_uploading,
    null => context.t.folder_album_creating,
  };
  final name = job.albumName;
  if (name == null || name.isEmpty) {
    return phase;
  }
  return '$name · $phase';
}
