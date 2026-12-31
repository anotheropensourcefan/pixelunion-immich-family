import 'package:auto_route/auto_route.dart';
import 'package:flutter/material.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:immich_mobile/domain/models/album/album.model.dart';
import 'package:immich_mobile/domain/utils/companion_album.dart';
import 'package:immich_mobile/generated/translations.g.dart';
import 'package:immich_mobile/providers/infrastructure/album.provider.dart';
import 'package:immich_mobile/providers/infrastructure/companion_album.provider.dart';
import 'package:immich_mobile/providers/infrastructure/remote_album.provider.dart';
import 'package:immich_mobile/routing/router.dart';
import 'package:immich_mobile/widgets/common/immich_toast.dart';

Future<void> inviteUsersToAlbum(BuildContext context, WidgetRef ref, RemoteAlbum album) async {
  final invite = await context.pushRoute<AlbumShareInvite>(UserSelectionRoute(album: album));
  if (invite == null || invite.userIds.isEmpty) {
    return;
  }

  try {
    var targetAlbumId = album.id;
    if (invite.favoritesOnly) {
      final companion = await ref.read(companionAlbumServiceProvider).ensureCompanion(album);
      targetAlbumId = companion.id;
      await ref.read(remoteAlbumProvider.notifier).refresh();
    }

    await ref.read(remoteAlbumProvider.notifier).addUsers(targetAlbumId, invite.userIds, role: invite.role);
    invalidateAlbumAccess(ref, album.id);
    if (targetAlbumId != album.id) {
      invalidateAlbumAccess(ref, targetAlbumId);
    }
    if (!context.mounted) {
      return;
    }

    ImmichToast.show(
      context: context,
      msg: context.t.users_added_to_album_count(count: invite.userIds.length),
      toastType: ToastType.success,
    );
  } catch (error) {
    if (!context.mounted) {
      return;
    }

    ImmichToast.show(context: context, msg: 'Failed to add users to album: $error', toastType: ToastType.error);
  }
}
