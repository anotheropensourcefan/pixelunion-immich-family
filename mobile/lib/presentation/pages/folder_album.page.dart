import 'dart:async';

import 'package:auto_route/auto_route.dart';
import 'package:flutter/material.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:immich_mobile/domain/models/album/local_album.model.dart';
import 'package:immich_mobile/domain/services/folder_album.service.dart';
import 'package:immich_mobile/extensions/build_context_extensions.dart';
import 'package:immich_mobile/extensions/theme_extensions.dart';
import 'package:immich_mobile/generated/translations.g.dart';
import 'package:immich_mobile/pages/common/large_leading_tile.dart';
import 'package:immich_mobile/presentation/widgets/images/local_album_thumbnail.widget.dart';
import 'package:immich_mobile/providers/backup/asset_upload_progress.provider.dart';
import 'package:immich_mobile/providers/infrastructure/album.provider.dart';
import 'package:immich_mobile/providers/infrastructure/folder_album.provider.dart';
import 'package:immich_mobile/providers/infrastructure/readonly_mode.provider.dart';
import 'package:immich_mobile/providers/infrastructure/toast.provider.dart';
import 'package:immich_mobile/providers/user.provider.dart';
import 'package:immich_mobile/routing/router.dart';
import 'package:immich_mobile/services/foreground_upload.service.dart';
import 'package:immich_mobile/utils/error_handler.dart';
import 'package:immich_mobile/widgets/common/search_field.dart';

@RoutePage()
class FolderAlbumPage extends HookConsumerWidget {
  const FolderAlbumPage({super.key, this.album});

  final LocalAlbum? album;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final searchQuery = useState('');
    final searchController = useTextEditingController();
    final isSearchMode = useState(false);
    final phase = useState<FolderAlbumPhase?>(null);
    final creating = useState(false);
    final cancelToken = useRef<Completer<void>?>(null);
    final readonly = ref.watch(readonlyModeProvider);
    final albumsAsync = ref.watch(localAlbumProvider);
    final uploadProgress = ref.watch(assetUploadProgressProvider);

    Future<void> createFromAlbum(LocalAlbum localAlbum) async {
      if (creating.value) {
        return;
      }

      if (readonly) {
        if (album != null && context.mounted) {
          await context.maybePop();
        }
        return;
      }

      final user = ref.read(currentUserProvider);
      if (user == null) {
        return;
      }

      final albumName = await _askAlbumName(context, localAlbum.name);
      if (albumName == null || albumName.isEmpty || !context.mounted) {
        if (album != null && context.mounted) {
          await context.maybePop();
        }
        return;
      }

      creating.value = true;
      phase.value = FolderAlbumPhase.hashing;
      final token = Completer<void>();
      cancelToken.value = token;
      final progress = ref.read(assetUploadProgressProvider.notifier);
      final cancelTokenNotifier = ref.read(manualUploadCancelTokenProvider.notifier);
      final albumNotifier = ref.read(remoteAlbumProvider.notifier);
      final toast = ref.read(toastServiceProvider);
      cancelTokenNotifier.state = token;

      try {
        final result = await ref
            .read(folderAlbumServiceProvider)
            .createFromLocalFolder(
              localAlbum: localAlbum,
              owner: user,
              albumName: albumName,
              cancelToken: token,
              onPhase: (next) {
                if (context.mounted) {
                  phase.value = next;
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

        await albumNotifier.refresh();
        if (!context.mounted) {
          return;
        }

        toast.success(context.t.folder_album_success(name: result.album.name));
        await context.replaceRoute(RemoteAlbumRoute(album: result.album));
      } on FolderAlbumCancelled {
        if (album != null && context.mounted) {
          await context.maybePop();
        }
      } catch (error, stack) {
        handleError(error, stack: stack, description: 'Failed to create album from local folder');
        if (context.mounted) {
          toast.error(context.t.folder_album_failed);
        }
      } finally {
        if (context.mounted) {
          creating.value = false;
          phase.value = null;
          cancelToken.value = null;
        }
        if (cancelTokenNotifier.state == token) {
          cancelTokenNotifier.state = null;
        }
        progress.clear();
      }
    }

    useEffect(() {
      final selected = album;
      if (selected == null) {
        return null;
      }

      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted) {
          unawaited(createFromAlbum(selected));
        }
      });
      return null;
    }, const []);

    final albums = albumsAsync.valueOrNull ?? const <LocalAlbum>[];
    final filteredAlbums = albums.where((item) {
      if (searchQuery.value.isEmpty) {
        return true;
      }
      return item.name.toLowerCase().contains(searchQuery.value.toLowerCase());
    }).toList();

    final progressValues = uploadProgress.values.where((value) => value >= 0).toList(growable: false);
    final overallProgress = progressValues.isEmpty
        ? null
        : progressValues.reduce((a, b) => a + b) / progressValues.length;

    return Scaffold(
      appBar: AppBar(
        title: isSearchMode.value
            ? SearchField(
                hintText: context.t.search_albums,
                autofocus: true,
                controller: searchController,
                onChanged: (value) => searchQuery.value = value.trim(),
              )
            : Text(context.t.folder_album_title),
        actions: [
          if (album == null && !isSearchMode.value)
            IconButton(
              icon: const Icon(Icons.search),
              onPressed: () {
                isSearchMode.value = true;
                searchQuery.value = '';
              },
            )
          else if (album == null)
            IconButton(
              icon: const Icon(Icons.close),
              onPressed: () {
                isSearchMode.value = false;
                searchQuery.value = '';
                searchController.clear();
              },
            ),
        ],
      ),
      body: Stack(
        children: [
          if (album != null)
            const SizedBox.expand()
          else
            albumsAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (error, _) => Center(child: Text(context.t.folder_album_failed)),
              data: (_) {
                if (filteredAlbums.isEmpty) {
                  return Center(
                    child: Text(
                      searchQuery.value.isEmpty ? context.t.folder_album_empty : context.t.album_search_not_found,
                    ),
                  );
                }

                return ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    Text(context.t.folder_album_intro, style: context.textTheme.bodyMedium),
                    const SizedBox(height: 16),
                    for (final localAlbum in filteredAlbums)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: LargeLeadingTile(
                          leadingPadding: const EdgeInsets.only(right: 16),
                          leading: SizedBox(width: 80, height: 80, child: LocalAlbumThumbnail(albumId: localAlbum.id)),
                          title: Text(
                            localAlbum.name,
                            style: context.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
                          ),
                          subtitle: Text(
                            context.t.items_count(count: localAlbum.assetCount),
                            style: context.textTheme.bodyMedium?.copyWith(
                              color: context.colorScheme.onSurfaceSecondary,
                            ),
                          ),
                          onTap: readonly ? () {} : () => unawaited(createFromAlbum(localAlbum)),
                          disabled: readonly || creating.value,
                        ),
                      ),
                  ],
                );
              },
            ),
          if (creating.value)
            ColoredBox(
              color: context.scaffoldBackgroundColor.withValues(alpha: 0.85),
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      CircularProgressIndicator(
                        value: phase.value == FolderAlbumPhase.uploading ? overallProgress : null,
                      ),
                      const SizedBox(height: 16),
                      Text(_phaseLabel(context, phase.value), style: context.textTheme.titleSmall),
                      const SizedBox(height: 16),
                      TextButton(
                        onPressed: () {
                          final token = cancelToken.value;
                          if (token != null && !token.isCompleted) {
                            token.complete();
                          }
                        },
                        child: Text(context.t.cancel),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

String _phaseLabel(BuildContext context, FolderAlbumPhase? phase) {
  return switch (phase) {
    FolderAlbumPhase.hashing => context.t.folder_album_hashing,
    FolderAlbumPhase.creating => context.t.folder_album_creating,
    FolderAlbumPhase.uploading => context.t.folder_album_uploading,
    null => context.t.folder_album_creating,
  };
}

Future<String?> _askAlbumName(BuildContext context, String initialName) async {
  final controller = TextEditingController(text: initialName);
  final result = await showDialog<String>(
    context: context,
    builder: (context) {
      return AlertDialog(
        title: Text(context.t.folder_album_title),
        content: TextField(
          controller: controller,
          autofocus: true,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(hintText: context.t.folder_album_name_hint),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(context.t.cancel)),
          TextButton(onPressed: () => Navigator.of(context).pop(controller.text.trim()), child: Text(context.t.create)),
        ],
      );
    },
  );
  controller.dispose();
  return result;
}
