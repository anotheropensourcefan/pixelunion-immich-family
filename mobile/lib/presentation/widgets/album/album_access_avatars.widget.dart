import 'package:flutter/material.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:immich_mobile/domain/models/album/album.model.dart';
import 'package:immich_mobile/extensions/build_context_extensions.dart';
import 'package:immich_mobile/extensions/theme_extensions.dart';
import 'package:immich_mobile/generated/translations.g.dart';
import 'package:immich_mobile/providers/infrastructure/remote_album.provider.dart';
import 'package:immich_mobile/utils/album_access.utils.dart';
import 'package:immich_mobile/widgets/common/user_circle_avatar.dart';

class AlbumAccessAvatars extends ConsumerWidget {
  const AlbumAccessAvatars({
    super.key,
    required this.albumId,
    this.onTap,
    this.size = 22,
    this.maxVisible = 4,
    this.showRole = false,
    this.currentUserId,
  });

  final String albumId;
  final VoidCallback? onTap;
  final double size;
  final int maxVisible;
  final bool showRole;
  final String? currentUserId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final membersAsync = ref.watch(remoteAlbumMembersProvider(albumId));

    return membersAsync.maybeWhen(
      data: (members) {
        if (members.isEmpty) {
          return const SizedBox.shrink();
        }

        final visible = members.take(maxVisible).toList();
        final overflow = members.length - visible.length;
        AlbumUserRole? currentRole;
        if (showRole && currentUserId != null) {
          for (final member in members) {
            if (member.user.id == currentUserId) {
              currentRole = member.role;
              break;
            }
          }
        }

        final avatars = Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < visible.length; i++)
              Padding(
                padding: EdgeInsets.only(left: i == 0 ? 0 : 4),
                child: Tooltip(
                  message: '${visible[i].user.name} · ${albumUserRoleLabel(context.t, visible[i].role)}',
                  child: UserCircleAvatar(user: visible[i].user, size: size, hasBorder: true),
                ),
              ),
            if (overflow > 0)
              Padding(
                padding: const EdgeInsets.only(left: 4),
                child: Text(
                  '+$overflow',
                  style: context.textTheme.labelSmall?.copyWith(color: context.colorScheme.onSurfaceSecondary),
                ),
              ),
            if (currentRole != null) ...[
              const SizedBox(width: 8),
              Text(
                albumUserRoleLabel(context.t, currentRole),
                style: context.textTheme.labelSmall?.copyWith(color: context.colorScheme.onSurfaceSecondary),
              ),
            ],
          ],
        );

        if (onTap == null) {
          return avatars;
        }

        return GestureDetector(onTap: onTap, behavior: HitTestBehavior.opaque, child: avatars);
      },
      orElse: () => const SizedBox.shrink(),
    );
  }
}

class AlbumAccessMemberList extends ConsumerWidget {
  const AlbumAccessMemberList({super.key, required this.albumId, this.onTap});

  final String albumId;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final membersAsync = ref.watch(remoteAlbumMembersProvider(albumId));

    return membersAsync.maybeWhen(
      data: (members) {
        if (members.isEmpty) {
          return const SizedBox.shrink();
        }

        final content = Padding(
          padding: const EdgeInsets.only(left: 8, top: 4),
          child: Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              for (final member in members)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    UserCircleAvatar(user: member.user, size: 20, hasBorder: true),
                    const SizedBox(width: 6),
                    Text(
                      '${member.user.name} · ${albumUserRoleLabel(context.t, member.role)}',
                      style: context.textTheme.labelMedium?.copyWith(color: context.colorScheme.onSurfaceSecondary),
                    ),
                  ],
                ),
            ],
          ),
        );

        if (onTap == null) {
          return content;
        }

        return GestureDetector(onTap: onTap, behavior: HitTestBehavior.opaque, child: content);
      },
      orElse: () => const SizedBox.shrink(),
    );
  }
}
