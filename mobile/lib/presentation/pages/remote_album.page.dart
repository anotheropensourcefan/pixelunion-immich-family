import 'dart:async';

import 'package:auto_route/auto_route.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:immich_mobile/domain/models/album/album.model.dart';
import 'package:immich_mobile/domain/models/asset/base_asset.model.dart';
import 'package:immich_mobile/domain/models/server_capability.model.dart';
import 'package:immich_mobile/domain/models/user.model.dart';
import 'package:immich_mobile/domain/services/remote_album.service.dart';
import 'package:immich_mobile/domain/services/timeline.service.dart';
import 'package:immich_mobile/domain/utils/album_hidden_description.dart';
import 'package:immich_mobile/domain/utils/subalbum_name.dart';
import 'package:immich_mobile/extensions/build_context_extensions.dart';
import 'package:immich_mobile/generated/translations.g.dart';
import 'package:immich_mobile/models/search/view_search_filter.dart';
import 'package:immich_mobile/presentation/widgets/album/album_share.dart';
import 'package:immich_mobile/presentation/widgets/album/auto_album_banner.widget.dart';
import 'package:immich_mobile/presentation/widgets/album/pending_uploads_banner.widget.dart';
import 'package:immich_mobile/presentation/widgets/album/subalbum_children.widget.dart';
import 'package:immich_mobile/presentation/widgets/album/subalbum_name_modal.widget.dart';
import 'package:immich_mobile/presentation/widgets/bottom_sheet/remote_album_bottom_sheet.widget.dart';
import 'package:immich_mobile/presentation/widgets/remote_album/album_option.widget.dart';
import 'package:immich_mobile/presentation/widgets/search/shared_filter_timeline.widget.dart';
import 'package:immich_mobile/providers/infrastructure/album.provider.dart';
import 'package:immich_mobile/providers/infrastructure/auto_album.provider.dart';
import 'package:immich_mobile/providers/infrastructure/current_album.provider.dart';
import 'package:immich_mobile/providers/infrastructure/timeline.provider.dart';
import 'package:immich_mobile/providers/server_info.provider.dart';
import 'package:immich_mobile/providers/user.provider.dart';
import 'package:immich_mobile/routing/router.dart';
import 'package:immich_mobile/widgets/common/immich_toast.dart';
import 'package:immich_mobile/widgets/common/remote_album_sliver_app_bar.dart';
import 'package:sliver_tools/sliver_tools.dart';

@RoutePage()
class RemoteAlbumPage extends ConsumerStatefulWidget {
  final RemoteAlbum album;

  const RemoteAlbumPage({super.key, required this.album});

  @override
  ConsumerState<RemoteAlbumPage> createState() => _RemoteAlbumPageState();
}

class _RemoteAlbumPageState extends ConsumerState<RemoteAlbumPage> {
  late RemoteAlbum _album;
  @override
  void initState() {
    super.initState();
    _album = widget.album;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      if (ref.read(autoAlbumProvider).containsKey(_album.id)) {
        unawaited(ref.read(autoAlbumProvider.notifier).syncAlbum(_album.id));
      }
    });
  }

  Future<void> addAssets(BuildContext context) async {
    final notifier = ref.read(remoteAlbumProvider.notifier);
    final albumAssets = await notifier.getAssets(_album.id);
    if (!context.mounted) {
      return;
    }

    final newAssets = await context.pushRoute<Set<BaseAsset>>(
      AssetSelectionTimelineRoute(lockedSelectionAssets: albumAssets.toSet()),
    );

    if (newAssets == null || newAssets.isEmpty) {
      return;
    }

    final added = await notifier.addAssetsToAlbum(_album.id, newAssets);
    if (!context.mounted) {
      return;
    }

    if (added > 0) {
      ImmichToast.show(
        context: context,
        msg: context.t.assets_added_to_album_count(count: added),
        toastType: ToastType.success,
      );
    }
  }

  Future<void> addUsers(BuildContext context) {
    return inviteUsersToAlbum(context, ref, _album);
  }

  Future<void> toggleAlbumOrder() async {
    await ref.read(remoteAlbumProvider.notifier).toggleAlbumOrder(_album.id);

    ref.invalidate(timelineServiceProvider);
  }

  Future<void> deleteAlbum(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: Text(context.t.delete_album),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                context.t.album_delete_confirmation(album: ref.read(companionAlbumIndexProvider).displayName(_album)),
              ),
              const SizedBox(height: 8),
              Text(context.t.album_delete_confirmation_description),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.of(context).pop(false), child: Text(context.t.cancel)),
            TextButton(
              onPressed: () => Navigator.of(context).pop(true),
              style: TextButton.styleFrom(foregroundColor: Theme.of(context).colorScheme.error),
              child: Text(context.t.delete_album),
            ),
          ],
        );
      },
    );

    if (confirmed == true) {
      try {
        if (!context.mounted) {
          return;
        }

        await ref.read(remoteAlbumProvider.notifier).deleteAlbum(_album.id);
        if (!context.mounted) {
          return;
        }

        ImmichToast.show(context: context, msg: context.t.album_deleted, toastType: ToastType.success);

        unawaited(context.pushRoute(const AlbumsRoute()));
      } catch (e) {
        if (!context.mounted) {
          return;
        }

        ImmichToast.show(
          context: context,
          msg: context.t.album_viewer_appbar_share_err_delete,
          toastType: ToastType.error,
        );
      }
    }
  }

  Future<void> showEditTitleAndDescription(BuildContext context) async {
    final result = await showDialog<_EditAlbumData?>(
      context: context,
      barrierDismissible: true,
      builder: (context) => _EditAlbumDialog(album: _album),
    );

    if (!context.mounted) {
      return;
    }

    if (result != null) {
      setState(() {
        _album = _album.copyWith(name: result.name, description: result.description ?? '');
      });
      unawaited(HapticFeedback.mediumImpact());
    }
  }

  Future<void> showActivity(BuildContext context) async {
    unawaited(context.pushRoute(ActivitiesRoute(album: _album)));
  }

  Future<void> createSubalbum(BuildContext context) async {
    final leaf = await showDialog<String?>(context: context, builder: (context) => const SubalbumNameModal());
    if (leaf == null || leaf.isEmpty || !context.mounted) {
      return;
    }

    try {
      final created = await ref
          .read(remoteAlbumProvider.notifier)
          .createAlbumWithAssets(title: SubalbumName.join(_album.name, leaf));
      if (!context.mounted) {
        return;
      }

      if (created != null) {
        ImmichToast.show(context: context, msg: context.t.subalbum_created, toastType: ToastType.success);
      }
    } catch (e) {
      if (!context.mounted) {
        return;
      }

      ImmichToast.show(context: context, msg: context.t.errors.unable_to_save_album, toastType: ToastType.error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(currentUserProvider);
    final isOwner = user != null ? user.id == _album.ownerId : false;
    final editorCanUpdate = ref.watch(
      serverInfoProvider.select((state) => state.serverVersion.supports(.albumEditorUpdate)),
    );

    return ProviderScope(
      overrides: [currentRemoteAlbumScopedProvider.overrideWithValue(_album)],
      child: SharedFilterTimeline(
        preset: albumViewSearchFilter(_album),
        origin: TimelineOrigin.remoteAlbum,
        createDefaultTimeline: (ref) => ref.watch(timelineFactoryProvider).remoteAlbum(albumId: _album.id),
        loadViewAssets: (ref) async =>
            List<BaseAsset>.from(await ref.read(remoteAlbumProvider.notifier).getAssets(_album.id)),
        leadingTopSliver: MultiSliver(
          children: [
            PendingUploadsBanner(albumId: _album.id),
            SliverToBoxAdapter(child: AutoAlbumBanner(album: _album)),
            SubalbumChildrenSliver(parent: _album),
          ],
        ),
        appBar: FutureBuilder<bool>(
          future: ref
              .watch(remoteAlbumServiceProvider)
              .getUserRole(_album.id, user?.id ?? '')
              .then((role) => role == AlbumUserRole.editor),
          builder: (_, snapshot) {
            final isEditor = snapshot.data ?? false;
            final canEdit = isOwner || (isEditor && editorCanUpdate);

            return RemoteAlbumSliverAppBar(
              kebabMenu: _AlbumKebabMenu(
                album: _album,
                onDeleteAlbum: () => deleteAlbum(context),
                onAddUsers: () => addUsers(context),
                onAddPhotos: isOwner || isEditor ? () => addAssets(context) : null,
                onCreateSubalbum: user != null ? () => createSubalbum(context) : null,
                onToggleAlbumOrder: () => toggleAlbumOrder(),
                onEditAlbum: canEdit ? () => showEditTitleAndDescription(context) : null,
                onCreateSharedLink: () => unawaited(context.pushRoute(SharedLinkEditRoute(albumId: _album.id))),
                onShowOptions: () => context.pushRoute(AlbumOptionsRoute(album: _album)),
              ),
              onEditTitle: canEdit ? () => showEditTitleAndDescription(context) : null,
              onActivity: () => showActivity(context),
            );
          },
        ),
        bottomSheet: RemoteAlbumBottomSheet(album: _album),
      ),
    );
  }
}

class _EditAlbumData {
  final String name;
  final String? description;

  const _EditAlbumData({required this.name, this.description});
}

class _EditAlbumDialog extends ConsumerStatefulWidget {
  final RemoteAlbum album;

  const _EditAlbumDialog({required this.album});

  @override
  ConsumerState<_EditAlbumDialog> createState() => _EditAlbumDialogState();
}

class _EditAlbumDialogState extends ConsumerState<_EditAlbumDialog> {
  late final TextEditingController titleController;
  late final TextEditingController descriptionController;
  final formKey = GlobalKey<FormState>();
  late final bool _editLeafOnly;

  @override
  void initState() {
    super.initState();
    final albums = ref.read(remoteAlbumProvider).albums;
    final companionIndex = ref.read(companionAlbumIndexProvider);
    _editLeafOnly = SubalbumName.isNested(widget.album, albums);
    titleController = TextEditingController(
      text: _editLeafOnly
          ? SubalbumName.leafName(companionIndex.displayName(widget.album))
          : companionIndex.displayName(widget.album),
    );
    descriptionController = TextEditingController(
      text: AlbumHiddenDescription.visible(widget.album.description),
    );
  }

  @override
  void dispose() {
    titleController.dispose();
    descriptionController.dispose();
    super.dispose();
  }

  Future<void> _handleSave() async {
    if (formKey.currentState?.validate() != true) {
      return;
    }

    try {
      final typedTitle = titleController.text.trim();
      final newDescription = AlbumHiddenDescription.write(
        visible: descriptionController.text.trim(),
        options: AlbumHiddenDescription.parse(widget.album.description),
      );
      final companionIndex = ref.read(companionAlbumIndexProvider);
      final naming = companionIndex.naming;
      final isCompanion = companionIndex.isCompanion(widget.album.id);
      final parentPath = SubalbumName.parentPath(widget.album.name);
      final String newTitle;
      if (_editLeafOnly && parentPath != null) {
        newTitle = SubalbumName.join(parentPath, typedTitle);
      } else if (isCompanion) {
        newTitle = naming.companionServerNameFromTyped(typedTitle);
      } else {
        newTitle = naming.parentServerNameFromTyped(typedTitle);
      }
      final oldTitle = widget.album.name;

      await ref
          .read(remoteAlbumProvider.notifier)
          .updateAlbum(widget.album.id, name: newTitle, description: newDescription);

      var childrenFailed = false;
      if (oldTitle != newTitle) {
        childrenFailed = await _renameDescendants(oldTitle: oldTitle, newTitle: newTitle);
      }

      if (!mounted) {
        return;
      }

      if (childrenFailed) {
        ImmichToast.show(context: context, msg: context.t.subalbum_rename_children_failed, toastType: ToastType.error);
      }

      Navigator.of(
        context,
      ).pop(_EditAlbumData(name: newTitle, description: newDescription.isEmpty ? null : newDescription));
    } catch (e) {
      if (!mounted) {
        return;
      }

      ImmichToast.show(context: context, msg: context.t.errors.unable_to_update_album_info, toastType: ToastType.error);
    }
  }

  Future<bool> _renameDescendants({required String oldTitle, required String newTitle}) async {
    final albums = [...ref.read(remoteAlbumProvider).albums];
    final descendants = SubalbumName.descendants(oldTitle, albums);
    final user = ref.read(currentUserProvider);
    final editorCanUpdate = ref.read(serverInfoProvider).serverVersion.supports(.albumEditorUpdate);
    final notifier = ref.read(remoteAlbumProvider.notifier);
    final service = ref.read(remoteAlbumServiceProvider);
    var failed = false;

    for (final child in descendants) {
      if (user == null || !await _canUpdateAlbum(child, user, editorCanUpdate, service)) {
        continue;
      }

      try {
        await notifier.updateAlbum(
          child.id,
          name: SubalbumName.rewrittenDescendantName(
            descendantName: child.name,
            oldParent: oldTitle,
            newParent: newTitle,
          ),
        );
      } catch (_) {
        failed = true;
      }
    }

    return failed;
  }

  Future<bool> _canUpdateAlbum(
    RemoteAlbum album,
    UserDto user,
    bool editorCanUpdate,
    RemoteAlbumService service,
  ) async {
    if (album.ownerId == user.id) {
      return true;
    }

    final role = await service.getUserRole(album.id, user.id);
    return role == AlbumUserRole.editor && editorCanUpdate;
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      insetPadding: const EdgeInsets.all(24),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(16))),
      child: SingleChildScrollView(
        child: Container(
          padding: const EdgeInsets.all(16),
          constraints: const BoxConstraints(maxWidth: 550),
          child: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Icon(Icons.edit_outlined, color: context.colorScheme.primary, size: 24),
                    const SizedBox(width: 12),
                    Text(context.t.edit_album, style: context.textTheme.titleMedium),
                  ],
                ),
                const SizedBox(height: 24),

                // Album Name
                Text(
                  context.t.album_name.toUpperCase(),
                  style: context.textTheme.labelSmall?.copyWith(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 4),
                TextFormField(
                  controller: titleController,
                  maxLines: 1,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: InputDecoration(
                    border: const OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(12))),
                    filled: true,
                    fillColor: context.colorScheme.surface,
                  ),
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return context.t.name_required;
                    }
                    if (_editLeafOnly && !SubalbumName.isValidLeaf(value)) {
                      return context.t.subalbum_name_contains_separator;
                    }

                    return null;
                  },
                ),
                const SizedBox(height: 18),

                // Description
                Text(
                  context.t.description.toUpperCase(),
                  style: context.textTheme.labelSmall?.copyWith(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 4),
                TextFormField(
                  controller: descriptionController,
                  maxLines: 4,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: InputDecoration(
                    border: const OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(12))),
                    filled: true,
                    fillColor: context.colorScheme.surface,
                  ),
                ),
                const SizedBox(height: 24),

                // Action Buttons
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(onPressed: () => Navigator.of(context).pop(null), child: Text(context.t.cancel)),
                    const SizedBox(width: 12),
                    FilledButton(onPressed: _handleSave, child: Text(context.t.save)),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _AlbumKebabMenu extends ConsumerWidget {
  final RemoteAlbum album;
  final VoidCallback? onDeleteAlbum;
  final VoidCallback? onAddUsers;
  final VoidCallback? onAddPhotos;
  final VoidCallback? onCreateSubalbum;
  final VoidCallback? onToggleAlbumOrder;
  final VoidCallback? onEditAlbum;
  final VoidCallback? onCreateSharedLink;
  final VoidCallback? onShowOptions;

  const _AlbumKebabMenu({
    required this.album,
    this.onDeleteAlbum,
    this.onAddUsers,
    this.onAddPhotos,
    this.onCreateSubalbum,
    this.onToggleAlbumOrder,
    this.onEditAlbum,
    this.onCreateSharedLink,
    this.onShowOptions,
  });

  double _calculateScrollProgress(FlexibleSpaceBarSettings? settings) {
    if (settings?.maxExtent == null || settings?.minExtent == null) {
      return 1.0;
    }

    final deltaExtent = settings!.maxExtent - settings.minExtent;
    if (deltaExtent <= 0.0) {
      return 1.0;
    }

    return (1.0 - (settings.currentExtent - settings.minExtent) / deltaExtent).clamp(0.0, 1.0);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = context.dependOnInheritedWidgetOfExactType<FlexibleSpaceBarSettings>();
    final scrollProgress = _calculateScrollProgress(settings);

    final iconColor = Color.lerp(Colors.white, context.primaryColor, scrollProgress);
    final iconShadows = [
      if (scrollProgress < 0.95)
        Shadow(offset: const Offset(0, 2), blurRadius: 5, color: Colors.black.withValues(alpha: 0.5))
      else
        const Shadow(offset: Offset(0, 2), blurRadius: 0, color: Colors.transparent),
    ];

    final user = ref.watch(currentUserProvider);
    final isOwner = user != null && user.id == album.ownerId;

    return RemoteAlbumOption(
      iconColor: iconColor,
      iconShadows: iconShadows,
      onDeleteAlbum: isOwner ? onDeleteAlbum : null,
      onAddUsers: isOwner ? onAddUsers : null,
      onAddPhotos: onAddPhotos,
      onCreateSubalbum: onCreateSubalbum,
      onToggleAlbumOrder: isOwner ? onToggleAlbumOrder : null,
      onEditAlbum: onEditAlbum,
      onCreateSharedLink: isOwner ? onCreateSharedLink : null,
      onShowOptions: onShowOptions,
    );
  }
}
