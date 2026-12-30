import 'package:auto_route/auto_route.dart';
import 'package:flutter/material.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:immich_mobile/generated/translations.g.dart';
import 'package:immich_mobile/providers/infrastructure/current_album.provider.dart';
import 'package:immich_mobile/providers/infrastructure/remote_album.provider.dart';
import 'package:immich_mobile/routing/router.dart';
import 'package:immich_mobile/utils/album_access.utils.dart';
import 'package:immich_mobile/widgets/common/user_circle_avatar.dart';

class RemoteAlbumSharedUserIcons extends ConsumerWidget {
  const RemoteAlbumSharedUserIcons({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final currentAlbum = ref.watch(currentRemoteAlbumProvider);
    if (currentAlbum == null) {
      return const SizedBox();
    }

    final membersAsync = ref.watch(remoteAlbumMembersProvider(currentAlbum.id));

    return membersAsync.maybeWhen(
      data: (members) {
        if (members.isEmpty) {
          return const SizedBox();
        }

        return GestureDetector(
          onTap: () => context.pushRoute(AlbumOptionsRoute(album: currentAlbum)),
          child: SizedBox(
            height: 50,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              itemBuilder: (context, index) {
                final member = members[index];
                return Padding(
                  padding: const EdgeInsets.only(right: 4.0),
                  child: Tooltip(
                    message: '${member.user.name} · ${albumUserRoleLabel(context.t, member.role)}',
                    child: UserCircleAvatar(user: member.user, size: 36, hasBorder: true),
                  ),
                );
              },
              itemCount: members.length,
            ),
          ),
        );
      },
      orElse: () => const SizedBox(),
    );
  }
}
