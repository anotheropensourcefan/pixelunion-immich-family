import 'dart:async';

import 'package:auto_route/auto_route.dart';
import 'package:flutter/material.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:immich_mobile/domain/models/album/album.model.dart';
import 'package:immich_mobile/domain/models/album/local_album.model.dart';
import 'package:immich_mobile/extensions/build_context_extensions.dart';
import 'package:immich_mobile/extensions/theme_extensions.dart';
import 'package:immich_mobile/generated/translations.g.dart';
import 'package:immich_mobile/pages/common/large_leading_tile.dart';
import 'package:immich_mobile/presentation/widgets/album/album_tile.dart';
import 'package:immich_mobile/presentation/widgets/images/local_album_thumbnail.widget.dart';
import 'package:immich_mobile/providers/infrastructure/album.provider.dart';
import 'package:immich_mobile/providers/infrastructure/folder_album_job.provider.dart';
import 'package:immich_mobile/providers/infrastructure/readonly_mode.provider.dart';
import 'package:immich_mobile/providers/infrastructure/remote_album.provider.dart';
import 'package:immich_mobile/providers/user.provider.dart';
import 'package:immich_mobile/widgets/common/confirm_dialog.dart';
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
    final selectedFolder = useState<LocalAlbum?>(album);
    final selectedTarget = useState<RemoteAlbum?>(null);
    final readonly = ref.watch(readonlyModeProvider);
    final albumsAsync = ref.watch(localAlbumProvider);
    final jobRunning = ref.watch(folderAlbumJobProvider.select((job) => job.isRunning));
    final pickingTarget = selectedFolder.value != null;

    useEffect(() {
      unawaited(ref.read(remoteAlbumProvider.notifier).refresh());
      return null;
    }, const []);

    void resetSearch() {
      isSearchMode.value = false;
      searchQuery.value = '';
      searchController.clear();
    }

    Future<void> startJob({required LocalAlbum localAlbum, String? albumName, String? targetAlbumId}) async {
      if (ref.read(folderAlbumJobProvider).isRunning || readonly) {
        return;
      }

      final user = ref.read(currentUserProvider);
      if (user == null) {
        return;
      }

      unawaited(
        ref
            .read(folderAlbumJobProvider.notifier)
            .start(localAlbum: localAlbum, owner: user, albumName: albumName, targetAlbumId: targetAlbumId),
      );

      if (context.mounted) {
        await context.maybePop();
      }
    }

    RemoteAlbum? currentTargetOf(LocalAlbum localAlbum) {
      final linkedId = localAlbum.linkedRemoteAlbumId;
      if (linkedId == null) {
        return null;
      }
      for (final remote in ref.read(remoteAlbumProvider).albums) {
        if (remote.id == linkedId) {
          return remote;
        }
      }
      return null;
    }

    Future<bool> confirmMoveIfNeeded({required LocalAlbum localAlbum, required String nextTargetName}) async {
      final current = currentTargetOf(localAlbum);
      if (current == null || current.name == nextTargetName) {
        return true;
      }

      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => ConfirmDialog(
          title: context.t.folder_album_move_title,
          content: context.t.folder_album_move_confirm(from: current.name, to: nextTargetName),
          ok: context.t.confirm,
        ),
      );
      return confirmed == true;
    }

    Future<void> confirmDefaultTarget(LocalAlbum localAlbum) async {
      final current = currentTargetOf(localAlbum);
      if (current != null) {
        await startJob(localAlbum: localAlbum, albumName: current.name, targetAlbumId: current.id);
        return;
      }
      await startJob(localAlbum: localAlbum, albumName: localAlbum.name);
    }

    Future<void> confirmSelectedTarget(LocalAlbum localAlbum) async {
      final target = selectedTarget.value;
      if (target == null) {
        await confirmDefaultTarget(localAlbum);
        return;
      }

      final current = currentTargetOf(localAlbum);
      if (current != null && current.id != target.id) {
        final confirmed = await showDialog<bool>(
          context: context,
          builder: (context) => ConfirmDialog(
            title: context.t.folder_album_move_title,
            content: context.t.folder_album_move_confirm(from: current.name, to: target.name),
            ok: context.t.confirm,
          ),
        );
        if (confirmed != true || !context.mounted) {
          return;
        }
      }

      await startJob(localAlbum: localAlbum, albumName: target.name, targetAlbumId: target.id);
    }

    Future<void> createNewTarget(LocalAlbum localAlbum) async {
      final albumName = await _askAlbumName(context, localAlbum.name);
      if (albumName == null || albumName.isEmpty || !context.mounted) {
        return;
      }

      final confirmed = await confirmMoveIfNeeded(localAlbum: localAlbum, nextTargetName: albumName);
      if (!confirmed || !context.mounted) {
        return;
      }

      await startJob(localAlbum: localAlbum, albumName: albumName);
    }

    Future<void> onBack() async {
      if (pickingTarget && album == null) {
        selectedFolder.value = null;
        selectedTarget.value = null;
        resetSearch();
        return;
      }
      await context.maybePop();
    }

    final localAlbums = albumsAsync.valueOrNull ?? const <LocalAlbum>[];
    final filteredLocalAlbums = localAlbums.where((item) {
      if (searchQuery.value.isEmpty) {
        return true;
      }
      return item.name.toLowerCase().contains(searchQuery.value.toLowerCase());
    }).toList();

    return PopScope(
      canPop: !(pickingTarget && album == null),
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          unawaited(onBack());
        }
      },
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(icon: const Icon(Icons.arrow_back), onPressed: () => unawaited(onBack())),
          title: isSearchMode.value
              ? SearchField(
                  hintText: context.t.search_albums,
                  autofocus: true,
                  controller: searchController,
                  onChanged: (value) => searchQuery.value = value.trim(),
                )
              : Text(pickingTarget ? context.t.folder_album_target_title : context.t.folder_album_title),
          actions: [
            if (!isSearchMode.value)
              IconButton(
                icon: const Icon(Icons.search),
                onPressed: () {
                  isSearchMode.value = true;
                  searchQuery.value = '';
                },
              )
            else
              IconButton(icon: const Icon(Icons.close), onPressed: resetSearch),
          ],
        ),
        body: pickingTarget
            ? _TargetPickerBody(
                localAlbum: selectedFolder.value!,
                searchQuery: searchQuery.value,
                selectedTargetId: selectedTarget.value?.id,
                readonly: readonly,
                jobRunning: jobRunning,
                onSelect: (remote) => selectedTarget.value = remote,
                onCreateNew: () => unawaited(createNewTarget(selectedFolder.value!)),
                onConfirm: () => unawaited(confirmSelectedTarget(selectedFolder.value!)),
              )
            : albumsAsync.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (error, _) => Center(child: Text(context.t.folder_album_failed)),
                data: (_) {
                  if (filteredLocalAlbums.isEmpty) {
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
                      for (final localAlbum in filteredLocalAlbums)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: LargeLeadingTile(
                            leadingPadding: const EdgeInsets.only(right: 16),
                            leading: SizedBox(
                              width: 80,
                              height: 80,
                              child: LocalAlbumThumbnail(albumId: localAlbum.id),
                            ),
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
                            onTap: readonly || jobRunning
                                ? () {}
                                : () {
                                    resetSearch();
                                    selectedTarget.value = null;
                                    selectedFolder.value = localAlbum;
                                  },
                            disabled: readonly || jobRunning,
                          ),
                        ),
                    ],
                  );
                },
              ),
      ),
    );
  }
}

class _TargetPickerBody extends ConsumerWidget {
  const _TargetPickerBody({
    required this.localAlbum,
    required this.searchQuery,
    required this.selectedTargetId,
    required this.readonly,
    required this.jobRunning,
    required this.onSelect,
    required this.onCreateNew,
    required this.onConfirm,
  });

  final LocalAlbum localAlbum;
  final String searchQuery;
  final String? selectedTargetId;
  final bool readonly;
  final bool jobRunning;
  final ValueChanged<RemoteAlbum> onSelect;
  final VoidCallback onCreateNew;
  final VoidCallback onConfirm;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider);
    final remoteAlbums = ref.watch(remoteAlbumProvider.select((state) => state.albums));
    final access = ref.watch(remoteAlbumAccessIndexProvider).valueOrNull;
    final currentTarget = _findAlbum(remoteAlbums, localAlbum.linkedRemoteAlbumId);
    final writableAlbums =
        remoteAlbums
            .where((album) {
              if (user == null) {
                return false;
              }
              if (album.ownerId == user.id) {
                return true;
              }
              return access?.roleOf(album.id, user.id) == AlbumUserRole.editor;
            })
            .where((album) {
              if (searchQuery.isEmpty) {
                return true;
              }
              return album.name.toLowerCase().contains(searchQuery.toLowerCase());
            })
            .toList()
          ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));

    final canAct = !readonly && !jobRunning;

    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text(context.t.folder_album_source(name: localAlbum.name), style: context.textTheme.titleSmall),
              const SizedBox(height: 8),
              Text(
                currentTarget == null
                    ? context.t.folder_album_no_target
                    : context.t.folder_album_current_target(name: currentTarget.name),
                style: context.textTheme.bodyMedium?.copyWith(color: context.colorScheme.onSurfaceSecondary),
              ),
              const SizedBox(height: 16),
              OutlinedButton.icon(
                onPressed: canAct ? onCreateNew : null,
                icon: const Icon(Icons.add),
                label: Text(context.t.folder_album_create_new),
              ),
              const SizedBox(height: 16),
              if (writableAlbums.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 24),
                  child: Center(
                    child: Text(
                      searchQuery.isEmpty ? context.t.folder_album_target_empty : context.t.album_search_not_found,
                    ),
                  ),
                )
              else
                for (final remoteAlbum in writableAlbums)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: const BorderRadius.all(Radius.circular(12)),
                        border: selectedTargetId == remoteAlbum.id
                            ? Border.all(color: context.colorScheme.primary, width: 2)
                            : null,
                      ),
                      child: AlbumTile(
                        album: remoteAlbum,
                        isOwner: remoteAlbum.ownerId == user?.id,
                        onAlbumSelected: canAct ? onSelect : null,
                      ),
                    ),
                  ),
            ],
          ),
        ),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: canAct ? onConfirm : null,
                child: Text(
                  selectedTargetId == null ? context.t.folder_album_use_default : context.t.folder_album_confirm_target,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

RemoteAlbum? _findAlbum(List<RemoteAlbum> albums, String? albumId) {
  if (albumId == null) {
    return null;
  }
  for (final album in albums) {
    if (album.id == albumId) {
      return album;
    }
  }
  return null;
}

Future<String?> _askAlbumName(BuildContext context, String initialName) async {
  final controller = TextEditingController(text: initialName);
  final result = await showDialog<String>(
    context: context,
    builder: (context) {
      return AlertDialog(
        title: Text(context.t.folder_album_create_new),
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
