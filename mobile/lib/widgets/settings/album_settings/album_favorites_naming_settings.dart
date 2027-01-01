import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:immich_mobile/domain/utils/album_favorites_naming.dart';
import 'package:immich_mobile/domain/utils/album_favorites_rename.dart';
import 'package:immich_mobile/generated/translations.g.dart';
import 'package:immich_mobile/providers/app_settings.provider.dart';
import 'package:immich_mobile/providers/infrastructure/album.provider.dart';
import 'package:immich_mobile/providers/infrastructure/companion_album.provider.dart';
import 'package:immich_mobile/providers/infrastructure/settings.provider.dart';
import 'package:immich_ui/immich_ui.dart';

class AlbumFavoritesNamingSettings extends HookConsumerWidget {
  const AlbumFavoritesNamingSettings({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final album = ref.watch(appConfigProvider.select((config) => config.album));
    final markTarget = useState(album.favoritesMarkTarget);
    final markerPosition = useState(album.favoritesMarkerPosition);
    final markerController = useTextEditingController(text: album.favoritesMarkerText);
    final saving = useState(false);

    AlbumFavoritesNaming draftNaming() {
      return AlbumFavoritesNaming(
        markTarget: markTarget.value,
        position: markerPosition.value,
        marker: markerController.text,
      );
    }

    Future<void> saveNaming() async {
      final previous = album.favoritesNaming;
      final next = draftNaming();
      if (AlbumFavoritesRename.namingEquals(previous, next) || saving.value) {
        return;
      }

      final renameAlbums = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(context.t.album_favorites_rename_title),
          content: Text(context.t.album_favorites_rename_message),
          actions: [
            TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(context.t.cancel)),
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: Text(context.t.album_favorites_rename_keep),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: Text(context.t.album_favorites_rename_update),
            ),
          ],
        ),
      );
      if (renameAlbums == null || !context.mounted) {
        markTarget.value = previous.markTarget;
        markerPosition.value = previous.position;
        markerController.text = previous.marker;
        return;
      }

      saving.value = true;
      try {
        await ref.read(settingsProvider).write(.albumFavoritesMarkTarget, next.markTarget);
        await ref.read(settingsProvider).write(.albumFavoritesMarkerPosition, next.position);
        await ref.read(settingsProvider).write(.albumFavoritesMarkerText, next.marker);
        ref.invalidate(appSettingsServiceProvider);
        await ref
            .read(companionAlbumServiceProvider)
            .applyNamingChange(previous: previous, renameAlbums: renameAlbums);
        await ref.read(remoteAlbumProvider.notifier).refresh();
      } finally {
        saving.value = false;
      }
    }

    return SettingsSubPageScaffold(
      settings: [
        SettingGroupTitle(
          title: context.t.album_favorites_naming,
          subtitle: context.t.album_favorites_naming_subtitle,
          icon: Icons.favorite_outline,
        ),
        SettingGroupTitle(title: context.t.album_favorites_marked_album),
        SettingsRadioListTile(
          groups: [
            SettingsRadioGroup(
              title: context.t.album_favorites_mark_favorites,
              value: AlbumFavoritesMarkTarget.favorites,
            ),
            SettingsRadioGroup(
              title: context.t.album_favorites_mark_original,
              value: AlbumFavoritesMarkTarget.original,
            ),
          ],
          groupBy: markTarget.value,
          onRadioChanged: (AlbumFavoritesMarkTarget? value) {
            if (value == null) {
              return;
            }
            markTarget.value = value;
          },
        ),
        SettingGroupTitle(title: context.t.album_favorites_marker_position),
        SettingsRadioListTile(
          groups: [
            SettingsRadioGroup(
              title: context.t.album_favorites_marker_suffix,
              value: AlbumFavoritesMarkerPosition.suffix,
            ),
            SettingsRadioGroup(
              title: context.t.album_favorites_marker_prefix,
              value: AlbumFavoritesMarkerPosition.prefix,
            ),
          ],
          groupBy: markerPosition.value,
          onRadioChanged: (AlbumFavoritesMarkerPosition? value) {
            if (value == null) {
              return;
            }
            markerPosition.value = value;
          },
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: TextField(
            controller: markerController,
            decoration: InputDecoration(labelText: context.t.album_favorites_marker_text),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: FilledButton(
            onPressed: saving.value ? null : () => unawaited(saveNaming()),
            child: Text(context.t.album_favorites_naming_save),
          ),
        ),
      ],
      showDivider: true,
    );
  }
}
