import 'dart:async';

import 'package:auto_route/auto_route.dart';
import 'package:collection/collection.dart';
import 'package:flutter/material.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:immich_mobile/constants/enums.dart';
import 'package:immich_mobile/domain/models/asset/base_asset.model.dart';
import 'package:immich_mobile/domain/models/timeline.model.dart';
import 'package:immich_mobile/domain/services/timeline.service.dart';
import 'package:immich_mobile/extensions/build_context_extensions.dart';
import 'package:immich_mobile/extensions/datetime_extensions.dart';
import 'package:immich_mobile/extensions/theme_extensions.dart';
import 'package:immich_mobile/generated/translations.g.dart';
import 'package:immich_mobile/models/folder/recursive_folder.model.dart';
import 'package:immich_mobile/models/folder/root_folder.model.dart';
import 'package:immich_mobile/pages/common/large_leading_tile.dart';
import 'package:immich_mobile/presentation/widgets/asset_viewer/asset_viewer.page.dart';
import 'package:immich_mobile/presentation/widgets/bottom_sheet/general_bottom_sheet.widget.dart';
import 'package:immich_mobile/presentation/widgets/images/thumbnail_tile.widget.dart';
import 'package:immich_mobile/providers/folder.provider.dart';
import 'package:immich_mobile/providers/haptic_feedback.provider.dart';
import 'package:immich_mobile/providers/infrastructure/readonly_mode.provider.dart';
import 'package:immich_mobile/providers/infrastructure/timeline.provider.dart';
import 'package:immich_mobile/providers/timeline/multiselect.provider.dart';
import 'package:immich_mobile/routing/router.dart';
import 'package:immich_mobile/utils/bytes_units.dart';
import 'package:immich_mobile/widgets/common/immich_toast.dart';
import 'package:intl/intl.dart';

RecursiveFolder? _findFolderInStructure(RootFolder rootFolder, RecursiveFolder targetFolder) {
  for (final folder in rootFolder.subfolders) {
    if (targetFolder.path == '/' && folder.path.isEmpty && folder.name == targetFolder.name) {
      return folder;
    }

    if (folder.path == targetFolder.path && folder.name == targetFolder.name) {
      return folder;
    }

    if (folder.subfolders.isNotEmpty) {
      final found = _findFolderInStructure(folder, targetFolder);
      if (found != null) {
        return found;
      }
    }
  }
  return null;
}

TimelineService _folderTimeline(List<BaseAsset> assets) {
  return TimelineService((
    assetSource: (index, count) async => assets.skip(index).take(count).toList(growable: false),
    bucketSource: () => Stream.value([Bucket(assetCount: assets.length)]),
    origin: TimelineOrigin.folder,
  ));
}

@RoutePage()
class FolderPage extends HookConsumerWidget {
  final RecursiveFolder? folder;

  const FolderPage({super.key, this.folder});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final folderState = ref.watch(folderStructureProvider);
    final currentFolder = useState<RecursiveFolder?>(folder);
    final sortOrder = useState<SortOrder>(SortOrder.asc);

    useEffect(() {
      if (folder == null) {
        unawaited(ref.read(folderStructureProvider.notifier).fetchFolders(sortOrder.value));
      }
      return null;
    }, []);

    // Update current folder when root structure changes
    useEffect(() {
      if (folder != null && folderState.hasValue) {
        final updatedFolder = _findFolderInStructure(folderState.value!, folder!);
        if (updatedFolder != null) {
          currentFolder.value = updatedFolder;
        }
      }
      return null;
    }, [folderState]);

    void onToggleSortOrder() {
      final newOrder = sortOrder.value == SortOrder.asc ? SortOrder.desc : SortOrder.asc;

      unawaited(ref.read(folderStructureProvider.notifier).fetchFolders(newOrder));

      sortOrder.value = newOrder;
    }

    final RootFolder? activeFolder = folder == null ? folderState.valueOrNull : currentFolder.value;
    final folderAssets = activeFolder == null
        ? const <RemoteAssetExif>[]
        : ref.watch(folderRenderListProvider(activeFolder)).valueOrNull ?? const <RemoteAssetExif>[];

    return ProviderScope(
      key: ValueKey('${activeFolder?.path ?? ''}|${sortOrder.value}|${folderAssets.length}'),
      overrides: [
        timelineServiceProvider.overrideWith((ref) {
          final timelineService = _folderTimeline(folderAssets);
          ref.onDispose(timelineService.dispose);
          return timelineService;
        }),
      ],
      child: _FolderPageBody(
        folder: folder,
        currentFolder: currentFolder.value,
        sortOrder: sortOrder.value,
        folderState: folderState,
        onToggleSortOrder: onToggleSortOrder,
      ),
    );
  }
}

class _FolderPageBody extends ConsumerWidget {
  const _FolderPageBody({
    required this.folder,
    required this.currentFolder,
    required this.sortOrder,
    required this.folderState,
    required this.onToggleSortOrder,
  });

  final RecursiveFolder? folder;
  final RecursiveFolder? currentFolder;
  final SortOrder sortOrder;
  final AsyncValue<RootFolder> folderState;
  final VoidCallback onToggleSortOrder;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isSelecting = ref.watch(multiSelectProvider.select((state) => state.isEnabled));
    final selectedCount = ref.watch(multiSelectProvider.select((state) => state.selectedAssets.length));
    final readonly = ref.watch(readonlyModeProvider);
    final RootFolder? activeFolder = folder == null ? folderState.valueOrNull : currentFolder;
    final folderAssets = activeFolder == null
        ? const <RemoteAssetExif>[]
        : ref.watch(folderRenderListProvider(activeFolder)).valueOrNull ?? const <RemoteAssetExif>[];

    return PopScope(
      canPop: !isSelecting,
      onPopInvokedWithResult: (_, _) {
        if (isSelecting) {
          ref.read(multiSelectProvider.notifier).reset();
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            isSelecting ? context.t.selected_count(count: selectedCount) : (currentFolder?.name ?? context.t.folders),
          ),
          elevation: 0,
          centerTitle: false,
          leading: isSelecting
              ? IconButton(
                  icon: const Icon(Icons.close_rounded),
                  onPressed: () => ref.read(multiSelectProvider.notifier).reset(),
                )
              : null,
          actions: [
            if (!readonly && folderAssets.isNotEmpty) _FolderSelectAllButton(assets: folderAssets),
            if (!isSelecting) IconButton(icon: const Icon(Icons.swap_vert), onPressed: onToggleSortOrder),
          ],
        ),
        body: Stack(
          children: [
            folderState.when(
              data: (rootFolder) {
                if (folder == null) {
                  return FolderContent(folder: rootFolder, sortOrder: sortOrder);
                } else {
                  return FolderContent(folder: currentFolder, sortOrder: sortOrder);
                }
              },
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (error, stack) {
                ImmichToast.show(context: context, msg: context.t.failed_to_load_folder, toastType: ToastType.error);
                return Center(child: Text(context.t.failed_to_load_folder));
              },
            ),
            if (isSelecting) const GeneralBottomSheet(),
          ],
        ),
      ),
    );
  }
}

class FolderContent extends HookConsumerWidget {
  final RootFolder? folder;
  final SortOrder sortOrder;

  const FolderContent({super.key, this.folder, this.sortOrder = SortOrder.asc});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final folderRenderlist = ref.watch(folderRenderListProvider(folder!));

    // Initial asset fetch
    useEffect(() {
      if (folder == null) {
        return;
      }
      unawaited(ref.read(folderRenderListProvider(folder!).notifier).fetchAssets(sortOrder));
      return null;
    }, [folder, sortOrder]);

    if (folder == null) {
      return Center(child: Text(context.t.folder_not_found));
    }

    String getSubtitle(int subFolderCount) {
      if (subFolderCount > 0) {
        return "$subFolderCount ${context.t.folders}".toLowerCase();
      }

      if (subFolderCount == 1) {
        return "1 ${context.t.folder}".toLowerCase();
      }

      return "";
    }

    return Column(
      children: [
        FolderPath(currentFolder: folder!),
        Expanded(
          child: folderRenderlist.when(
            data: (folderAssets) {
              if (folder!.subfolders.isEmpty && folderAssets.isEmpty) {
                return Center(child: Text(context.t.empty_folder));
              }

              return ListView(
                children: [
                  if (folder!.subfolders.isNotEmpty)
                    ...folder!.subfolders.map(
                      (subfolder) => LargeLeadingTile(
                        leading: Icon(Icons.folder, color: context.primaryColor, size: 48),
                        title: Text(
                          subfolder.name,
                          softWrap: false,
                          overflow: TextOverflow.ellipsis,
                          style: context.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
                        ),
                        subtitle: subfolder.subfolders.isNotEmpty
                            ? Text(
                                getSubtitle(subfolder.subfolders.length),
                                style: context.textTheme.bodyMedium?.copyWith(
                                  color: context.colorScheme.onSurfaceSecondary,
                                ),
                              )
                            : null,
                        onTap: () => context.pushRoute(FolderRoute(folder: subfolder)),
                      ),
                    ),
                  if (folderAssets.isNotEmpty)
                    ...folderAssets.mapIndexed(
                      (index, asset) => _FolderAssetTile(asset: asset, index: index, folderAssets: folderAssets),
                    ),
                ],
              );
            },
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (error, stack) {
              ImmichToast.show(context: context, msg: context.t.failed_to_load_assets, toastType: ToastType.error);
              return Center(child: Text(context.t.failed_to_load_assets));
            },
          ),
        ),
      ],
    );
  }
}

class _FolderSelectAllButton extends ConsumerStatefulWidget {
  const _FolderSelectAllButton({required this.assets});

  final List<BaseAsset> assets;

  @override
  ConsumerState<_FolderSelectAllButton> createState() => _FolderSelectAllButtonState();
}

class _FolderSelectAllButtonState extends ConsumerState<_FolderSelectAllButton> {
  bool _busy = false;

  Future<void> _toggleSelectAll() async {
    if (_busy) {
      return;
    }

    setState(() => _busy = true);
    try {
      await ref.read(multiSelectProvider.notifier).toggleSelectAll(widget.assets);
      ref.read(hapticFeedbackProvider.notifier).heavyImpact();
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (ref.watch(readonlyModeProvider) || widget.assets.isEmpty) {
      return const SizedBox.shrink();
    }

    final selected = ref.watch(multiSelectProvider.select((state) => state.selectedAssets));
    final allSelected = widget.assets.isNotEmpty && widget.assets.every(selected.contains);
    final label = allSelected ? context.t.deselect_all : context.t.select_all;

    return TextButton(
      onPressed: _busy ? null : () => unawaited(_toggleSelectAll()),
      child: _busy
          ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
          : Text(label, style: context.textTheme.titleSmall?.copyWith(color: context.colorScheme.primary)),
    );
  }
}

class _FolderAssetTile extends ConsumerWidget {
  const _FolderAssetTile({required this.asset, required this.index, required this.folderAssets});

  final RemoteAssetExif asset;
  final int index;
  final List<RemoteAssetExif> folderAssets;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isSelecting = ref.watch(multiSelectProvider.select((state) => state.isEnabled));
    final isSelected = ref.watch(multiSelectProvider.select((state) => state.selectedAssets.contains(asset)));
    final readonly = ref.watch(readonlyModeProvider);

    void openViewer() {
      AssetViewer.setAsset(ref, asset);
      unawaited(
        context.pushRoute(AssetViewerRoute(initialIndex: index, timelineService: ref.read(timelineServiceProvider))),
      );
    }

    return GestureDetector(
      onLongPress: readonly
          ? null
          : () {
              if (isSelecting) {
                return;
              }
              ref.read(hapticFeedbackProvider.notifier).heavyImpact();
              ref.read(multiSelectProvider.notifier).toggleAssetSelection(asset);
            },
      child: LargeLeadingTile(
        selected: isSelected,
        onTap: () {
          if (isSelecting) {
            ref.read(multiSelectProvider.notifier).toggleAssetSelection(asset);
            return;
          }
          openViewer();
        },
        leading: ClipRRect(
          borderRadius: const BorderRadius.all(Radius.circular(15)),
          child: SizedBox(width: 80, height: 80, child: ThumbnailTile(asset)),
        ),
        title: Text(
          asset.name,
          maxLines: 2,
          softWrap: false,
          overflow: TextOverflow.ellipsis,
          style: context.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
        ),
        subtitle: Text(
          "${asset.exifInfo.fileSize != null ? "${formatBytes(asset.exifInfo.fileSize ?? 0)} • " : ""}${DateFormat.yMMMd(resolvedDateTimeLocale()).format(asset.createdAt.toLocal())}",
          style: context.textTheme.bodyMedium?.copyWith(color: context.colorScheme.onSurfaceSecondary),
        ),
      ),
    );
  }
}

class FolderPath extends StatelessWidget {
  final RootFolder currentFolder;

  const FolderPath({super.key, required this.currentFolder});

  @override
  Widget build(BuildContext context) {
    if (currentFolder.path.isEmpty || currentFolder.path == '/') {
      return const SizedBox.shrink();
    }

    return Container(
      width: double.infinity,
      alignment: Alignment.centerLeft,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.start,
            children: [
              Text(
                currentFolder.path,
                style: TextStyle(
                  fontFamily: 'GoogleSansCode',
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                  color: context.colorScheme.onSurface.withAlpha(175),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
