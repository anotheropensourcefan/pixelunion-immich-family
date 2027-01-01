import 'package:auto_route/auto_route.dart';
import 'package:flutter/material.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:immich_mobile/domain/models/album/album.model.dart';
import 'package:immich_mobile/generated/translations.g.dart';
import 'package:immich_mobile/presentation/pages/search/paginated_search.provider.dart';
import 'package:immich_mobile/presentation/widgets/album/album_sync_folder_picker.widget.dart';
import 'package:immich_mobile/providers/infrastructure/album_folder_sync.provider.dart';
import 'package:immich_mobile/providers/infrastructure/auto_album.provider.dart';
import 'package:immich_mobile/routing/router.dart';
import 'package:immich_mobile/widgets/common/immich_toast.dart';

enum AlbumCreateSetupAction { settings, sync, auto, open }

Future<AlbumCreateSetupAction?> showAlbumCreateSetupSheet(BuildContext context, RemoteAlbum album) {
  return showModalBottomSheet<AlbumCreateSetupAction>(
    context: context,
    builder: (context) => AlbumCreateSetupSheet(album: album),
  );
}

Future<void> runAlbumCreateSetupAction(
  BuildContext context,
  WidgetRef ref,
  RemoteAlbum album,
  AlbumCreateSetupAction action,
) async {
  switch (action) {
    case AlbumCreateSetupAction.settings:
      await context.pushRoute(AlbumOptionsRoute(album: album));
    case AlbumCreateSetupAction.sync:
      final selected = await pickAlbumSyncFolders(context, selected: const []);
      if (selected == null || !context.mounted) {
        return;
      }
      try {
        await saveAlbumSyncFolders(ref, album, selected);
      } catch (_) {
        if (context.mounted) {
          ImmichToast.show(context: context, msg: context.t.album_sync_failed, toastType: ToastType.error);
        }
      }
    case AlbumCreateSetupAction.auto:
      ref.read(paginatedSearchProvider.notifier).clear();
      ref.read(searchPreFilterProvider.notifier).clear();
      ref.read(autoAlbumEditProvider.notifier).start(album.id);
      await context.navigateTo(const SearchRoute());
    case AlbumCreateSetupAction.open:
      return;
  }
}

class AlbumCreateSetupSheet extends StatelessWidget {
  const AlbumCreateSetupSheet({super.key, required this.album});

  final RemoteAlbum album;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(context.t.album_create_setup_title, style: Theme.of(context).textTheme.titleMedium),
            ),
          ),
          ListTile(
            leading: const Icon(Icons.settings_outlined),
            title: Text(context.t.album_create_setup_settings),
            onTap: () => Navigator.of(context).pop(AlbumCreateSetupAction.settings),
          ),
          ListTile(
            leading: const Icon(Icons.sync),
            title: Text(context.t.album_create_setup_sync),
            onTap: () => Navigator.of(context).pop(AlbumCreateSetupAction.sync),
          ),
          ListTile(
            leading: const Icon(Icons.auto_fix_high),
            title: Text(context.t.album_create_setup_auto),
            onTap: () => Navigator.of(context).pop(AlbumCreateSetupAction.auto),
          ),
          ListTile(
            leading: const Icon(Icons.photo_album_outlined),
            title: Text(context.t.album_create_setup_open),
            onTap: () => Navigator.of(context).pop(AlbumCreateSetupAction.open),
          ),
        ],
      ),
    );
  }
}
