import 'dart:async';

import 'package:auto_route/auto_route.dart';
import 'package:collection/collection.dart';
import 'package:flutter/material.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:immich_mobile/domain/models/asset/base_asset.model.dart';
import 'package:immich_mobile/extensions/build_context_extensions.dart';
import 'package:immich_mobile/extensions/theme_extensions.dart';
import 'package:immich_mobile/generated/translations.g.dart';
import 'package:immich_mobile/presentation/widgets/album/album_access_avatars.widget.dart';
import 'package:immich_mobile/presentation/widgets/album/album_tile.dart';
import 'package:immich_mobile/presentation/widgets/asset_viewer/sheet_tile.widget.dart';
import 'package:immich_mobile/providers/asset_viewer/asset_viewer.provider.dart';
import 'package:immich_mobile/providers/infrastructure/album.provider.dart';
import 'package:immich_mobile/providers/user.provider.dart';
import 'package:immich_mobile/routing/router.dart';

class AppearsInDetails extends ConsumerWidget {
  final BaseAsset asset;

  const AppearsInDetails({super.key, required this.asset});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!asset.hasRemote) {
      return const SizedBox.shrink();
    }

    final remoteAssetId = switch (asset) {
      RemoteAsset(:final id) => id,
      LocalAsset(:final remoteAssetId) => remoteAssetId,
    };

    if (remoteAssetId == null) {
      return const SizedBox.shrink();
    }

    final userId = ref.watch(currentUserProvider)?.id;
    final assetAlbums = ref.watch(albumsContainingAssetProvider(remoteAssetId));
    final companionIndex = ref.watch(companionAlbumIndexProvider);

    return assetAlbums.when(
      data: (albums) {
        if (albums.isEmpty) {
          return const SizedBox.shrink();
        }

        final visibleAlbums = companionIndex.hideCompanions(albums)..sortBy((a) => companionIndex.displayName(a));

        if (visibleAlbums.isEmpty) {
          return const SizedBox.shrink();
        }

        return Padding(
          padding: const EdgeInsets.only(top: 16.0),
          child: Column(
            spacing: 12,
            children: [
              SheetTile(
                title: context.t.appears_in,
                titleStyle: context.textTheme.labelLarge?.copyWith(color: context.colorScheme.onSurfaceSecondary),
              ),
              Padding(
                padding: const EdgeInsets.only(left: 12),
                child: Column(
                  spacing: 12,
                  children: visibleAlbums.map((album) {
                    final isOwner = album.ownerId == userId;
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        AlbumTile(
                          album: album,
                          isOwner: isOwner,
                          displayName: companionIndex.displayName(album),
                          showAccess: false,
                          onAlbumSelected: (album) async {
                            ref.invalidate(assetViewerProvider);
                            unawaited(context.router.popAndPush(RemoteAlbumRoute(album: album)));
                          },
                        ),
                        Padding(
                          padding: const EdgeInsets.only(left: 8, top: 4),
                          child: Text(
                            context.t.album_access,
                            style: context.textTheme.labelSmall?.copyWith(
                              color: context.colorScheme.onSurfaceSecondary,
                            ),
                          ),
                        ),
                        AlbumAccessMemberList(
                          albumId: album.id,
                          onTap: () => context.pushRoute(AlbumOptionsRoute(album: album)),
                        ),
                      ],
                    );
                  }).toList(),
                ),
              ),
            ],
          ),
        );
      },
      loading: () => const SizedBox.shrink(),
      error: (_, _) => const SizedBox.shrink(),
    );
  }
}
