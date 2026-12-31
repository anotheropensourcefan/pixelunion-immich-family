import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:immich_mobile/domain/utils/album_favorites_naming.dart';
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
    final markTarget = useValueNotifier(album.favoritesMarkTarget);
    final markerPosition = useValueNotifier(album.favoritesMarkerPosition);
    final markerController = useTextEditingController(text: album.favoritesMarkerText);

    Future<void> persistCompanions() async {
      ref.invalidate(appSettingsServiceProvider);
      await ref.read(companionAlbumServiceProvider).applyNamingToExistingCompanions();
      await ref.read(remoteAlbumProvider.notifier).refresh();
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
            unawaited(() async {
              await ref.read(settingsProvider).write(.albumFavoritesMarkTarget, value);
              await persistCompanions();
            }());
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
            unawaited(() async {
              await ref.read(settingsProvider).write(.albumFavoritesMarkerPosition, value);
              await persistCompanions();
            }());
          },
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          child: TextField(
            controller: markerController,
            decoration: InputDecoration(labelText: context.t.album_favorites_marker_text),
            onSubmitted: (value) {
              unawaited(() async {
                await ref.read(settingsProvider).write(.albumFavoritesMarkerText, value);
                await persistCompanions();
              }());
            },
          ),
        ),
      ],
      showDivider: true,
    );
  }
}
