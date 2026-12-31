import 'package:auto_route/auto_route.dart';
import 'package:flutter/material.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:immich_mobile/domain/models/album/album.model.dart';
import 'package:immich_mobile/domain/utils/subalbum_name.dart';
import 'package:immich_mobile/extensions/build_context_extensions.dart';
import 'package:immich_mobile/generated/translations.g.dart';
import 'package:immich_mobile/presentation/widgets/album/album_tile.dart';
import 'package:immich_mobile/providers/infrastructure/album.provider.dart';
import 'package:immich_mobile/providers/user.provider.dart';
import 'package:immich_mobile/routing/router.dart';

class SubalbumChildrenSliver extends ConsumerWidget {
  const SubalbumChildrenSliver({super.key, required this.parent});

  final RemoteAlbum parent;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final albums = ref.watch(remoteAlbumProvider.select((state) => state.albums));
    final companionIndex = ref.watch(companionAlbumIndexProvider);
    final children = companionIndex.hideCompanions([...SubalbumName.directChildren(parent, albums)])
      ..sort(
        (a, b) => companionIndex.displayName(a).toLowerCase().compareTo(companionIndex.displayName(b).toLowerCase()),
      );
    final userId = ref.watch(currentUserProvider.select((user) => user?.id));

    if (children.isEmpty) {
      return const SliverToBoxAdapter(child: SizedBox.shrink());
    }

    return SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                context.t.subalbums,
                style: context.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
              ),
            ),
            for (final child in children)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: AlbumTile(
                  album: child,
                  isOwner: child.ownerId == userId,
                  displayName: companionIndex.uiName(child, albums),
                  onAlbumSelected: (album) => context.pushRoute(RemoteAlbumRoute(album: album)),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
