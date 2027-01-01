import 'package:auto_route/auto_route.dart';
import 'package:flutter/material.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:immich_mobile/domain/models/album/album.model.dart';
import 'package:immich_mobile/domain/utils/subalbum_name.dart';
import 'package:immich_mobile/extensions/build_context_extensions.dart';
import 'package:immich_mobile/extensions/theme_extensions.dart';
import 'package:immich_mobile/generated/translations.g.dart';
import 'package:immich_mobile/pages/common/large_leading_tile.dart';
import 'package:immich_mobile/presentation/widgets/album/album_access_avatars.widget.dart';
import 'package:immich_mobile/presentation/widgets/images/thumbnail.widget.dart';
import 'package:immich_mobile/providers/infrastructure/album.provider.dart';
import 'package:immich_mobile/providers/infrastructure/asset.provider.dart';
import 'package:immich_mobile/providers/infrastructure/album_folder_sync.provider.dart';
import 'package:immich_mobile/providers/infrastructure/auto_album.provider.dart';
import 'package:immich_mobile/providers/infrastructure/remote_album.provider.dart';
import 'package:immich_mobile/providers/user.provider.dart';
import 'package:immich_mobile/routing/router.dart';

class AlbumTile extends ConsumerWidget {
  const AlbumTile({
    super.key,
    required this.album,
    required this.isOwner,
    this.onAlbumSelected,
    this.showAccess = true,
    this.displayName,
  });

  final RemoteAlbum album;
  final bool isOwner;
  final Function(RemoteAlbum)? onAlbumSelected;
  final bool showAccess;
  final String? displayName;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final albumThumbnailAsset = ref.watch(assetServiceProvider).getRemoteAsset(album.thumbnailAssetId ?? "");
    final userId = ref.watch(currentUserProvider.select((user) => user?.id));
    final isAutoAlbum =
        ref.watch(autoAlbumProvider.select((records) => records.containsKey(album.id))) ||
        ref.watch(albumHasAutoProvider(album.id));
    final isSyncAlbum = ref.watch(albumHasSyncProvider(album.id));
    final albums = ref.watch(remoteAlbumProvider.select((state) => state.albums));
    final companionIndex = ref.watch(companionAlbumIndexProvider);
    final subalbumCount = companionIndex.hideCompanions(SubalbumName.directChildren(album, albums)).length;

    return LargeLeadingTile(
      title: Row(
        children: [
          if (isSyncAlbum) ...[
            Icon(Icons.sync, size: 16, color: context.colorScheme.primary),
            const SizedBox(width: 4),
          ],
          if (isAutoAlbum) ...[
            Icon(Icons.auto_fix_high, size: 16, color: context.colorScheme.primary),
            const SizedBox(width: 4),
          ],
          Expanded(
            child: Text(
              displayName ?? album.name,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: context.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            SubalbumName.listSubtitle(
              itemsLabel: context.t.items_count(count: album.assetCount),
              subalbumCount: subalbumCount,
              subalbumsLabel: context.t.subalbums_count(count: subalbumCount),
              ownershipLabel: isOwner ? context.t.owned : context.t.shared_by_user(user: album.ownerName),
            ),
            overflow: TextOverflow.ellipsis,
            style: context.textTheme.bodyMedium?.copyWith(color: context.colorScheme.onSurfaceSecondary),
          ),
          if (showAccess)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: AlbumAccessAvatars(
                albumId: album.id,
                currentUserId: userId,
                showRole: true,
                onTap: () => context.pushRoute(AlbumOptionsRoute(album: album)),
              ),
            ),
        ],
      ),
      onTap: () => onAlbumSelected?.call(album),
      leadingPadding: const EdgeInsets.only(right: 16),
      leading: FutureBuilder(
        future: albumThumbnailAsset,
        builder: (context, snapshot) {
          return snapshot.hasData && snapshot.data != null
              ? ClipRRect(
                  borderRadius: const BorderRadius.all(Radius.circular(15)),
                  child: SizedBox(
                    width: 80,
                    height: 80,
                    child: Thumbnail.remote(
                      remoteId: album.thumbnailAssetId!,
                      thumbhash: snapshot.data!.thumbHash ?? "",
                    ),
                  ),
                )
              : SizedBox(
                  width: 80,
                  height: 80,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: context.colorScheme.surfaceContainer,
                      borderRadius: const BorderRadius.all(Radius.circular(16)),
                      border: Border.all(color: context.colorScheme.outline.withAlpha(50), width: 1),
                    ),
                    child: const Icon(Icons.photo_album_rounded, size: 24, color: Colors.grey),
                  ),
                );
        },
      ),
    );
  }
}
