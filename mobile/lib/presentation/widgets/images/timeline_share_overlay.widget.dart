import 'package:flutter/material.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:immich_mobile/domain/models/timeline.model.dart';
import 'package:immich_mobile/domain/models/user.model.dart';
import 'package:immich_mobile/providers/infrastructure/asset_share_overlay.provider.dart';
import 'package:immich_mobile/widgets/common/user_circle_avatar.dart';

class AssetTileShareOverlay extends ConsumerWidget {
  const AssetTileShareOverlay({super.key, required this.remoteAssetId, required this.mode});

  final String remoteAssetId;
  final TimelineShareOverlay mode;

  static const maxVisible = 3;
  static const avatarSize = 16.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (mode == TimelineShareOverlay.hidden) {
      return const SizedBox.shrink();
    }

    final overlayAsync = ref.watch(assetShareOverlayProvider(remoteAssetId));

    return overlayAsync.maybeWhen(
      data: (overlay) {
        if (overlay.isEmpty) {
          return const SizedBox.shrink();
        }

        return switch (mode) {
          TimelineShareOverlay.people => _PeopleOverlay(people: overlay.people),
          TimelineShareOverlay.albumNames => _AlbumNamesOverlay(albumNames: overlay.albumNames),
          TimelineShareOverlay.hidden => const SizedBox.shrink(),
        };
      },
      orElse: () => const SizedBox.shrink(),
    );
  }
}

class _PeopleOverlay extends StatelessWidget {
  const _PeopleOverlay({required this.people});

  final List<UserDto> people;

  @override
  Widget build(BuildContext context) {
    if (people.isEmpty) {
      return const SizedBox.shrink();
    }

    final visibleCount = people.length < AssetTileShareOverlay.maxVisible
        ? people.length
        : AssetTileShareOverlay.maxVisible;
    final overflow = people.length - visibleCount;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < visibleCount; i++)
          Padding(
            padding: EdgeInsets.only(left: i == 0 ? 0 : 2),
            child: UserCircleAvatar(user: people[i], size: AssetTileShareOverlay.avatarSize, hasBorder: true),
          ),
        if (overflow > 0) ...[const SizedBox(width: 2), _OverlayLabel('+$overflow')],
      ],
    );
  }
}

class _AlbumNamesOverlay extends StatelessWidget {
  const _AlbumNamesOverlay({required this.albumNames});

  final List<String> albumNames;

  @override
  Widget build(BuildContext context) {
    if (albumNames.isEmpty) {
      return const SizedBox.shrink();
    }

    final overflow = albumNames.length - 1;
    final label = overflow > 0 ? '${albumNames.first} +$overflow' : albumNames.first;

    return ConstrainedBox(constraints: const BoxConstraints(maxWidth: 72), child: _OverlayLabel(label));
  }
}

class _OverlayLabel extends StatelessWidget {
  const _OverlayLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: const TextStyle(
        color: Colors.white,
        fontSize: 10,
        fontWeight: FontWeight.bold,
        shadows: [Shadow(blurRadius: 5.0, color: Color.fromRGBO(0, 0, 0, 0.6))],
      ),
    );
  }
}
