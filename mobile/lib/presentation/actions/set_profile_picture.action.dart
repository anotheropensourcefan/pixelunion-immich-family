import 'dart:async';

import 'package:auto_route/auto_route.dart';
import 'package:flutter/material.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:immich_mobile/data/store.dart';
import 'package:immich_mobile/domain/models/asset/base_asset.model.dart';
import 'package:immich_mobile/domain/models/person.model.dart';
import 'package:immich_mobile/generated/translations.g.dart';
import 'package:immich_mobile/presentation/actions/action.dart';
import 'package:immich_mobile/presentation/widgets/people/profile_picture_target_sheet.widget.dart';
import 'package:immich_mobile/providers/infrastructure/album.provider.dart';
import 'package:immich_mobile/providers/infrastructure/current_album.provider.dart';
import 'package:immich_mobile/providers/infrastructure/toast.provider.dart';
import 'package:immich_mobile/providers/user.provider.dart';
import 'package:immich_mobile/routing/router.dart';
import 'package:immich_mobile/utils/error_handler.dart';

@visibleForTesting
List<Person> peopleFacesInPhoto(Iterable<Person> people) => [
  for (final person in people)
    if (person.id.isNotEmpty) person,
];

class SetProfilePictureAction extends ActionBuilder {
  final BaseAsset asset;

  const SetProfilePictureAction({required this.asset});

  @override
  ActionItem create(BuildContext context, WidgetRef ref) => ActionItem(
    icon: Icons.account_circle_outlined,
    label: context.t.set_as,
    onAction: () => _onAction(context, ref),
  );

  Future<void> _onAction(BuildContext context, WidgetRef ref) async {
    final remoteId = asset.remoteId;
    if (remoteId == null) {
      return;
    }

    List<Person> people = const [];
    try {
      people = await ref.read(Store.people).peopleOnAsset(remoteId);
    } catch (_) {
      people = const [];
    }

    final faces = peopleFacesInPhoto(people);
    final album = ref.read(currentRemoteAlbumProvider);
    final albumId = album?.id;
    final user = ref.read(currentUserProvider);
    final currentAsset = asset;
    final canSetUserProfile = currentAsset is RemoteAsset && user != null && currentAsset.ownerId == user.id;
    final canSetAlbumCover = albumId != null;

    if (!context.mounted) {
      return;
    }

    if (!canSetUserProfile && !canSetAlbumCover && faces.isEmpty) {
      return;
    }

    final choice = await showProfilePictureTargetSheet(
      context,
      people: faces,
      canSetAlbumCover: canSetAlbumCover,
      canSetUserProfile: canSetUserProfile,
    );
    if (choice == null || !context.mounted) {
      return;
    }

    switch (choice) {
      case UserProfilePictureTarget():
        unawaited(context.pushRoute(ProfilePictureCropRoute(asset: asset)));
      case AlbumCoverTarget():
        if (albumId != null) {
          await _setAlbumCover(context, ref, albumId: albumId, assetId: remoteId);
        }
      case PersonFeaturedPhotoTarget(:final person):
        unawaited(context.pushRoute(ProfilePictureCropRoute(asset: asset, person: person)));
    }
  }

  Future<void> _setAlbumCover(
    BuildContext context,
    WidgetRef ref, {
    required String albumId,
    required String assetId,
  }) async {
    try {
      await ref.read(remoteAlbumServiceProvider).updateAlbum(albumId, thumbnailAssetId: assetId);
      if (!context.mounted) {
        return;
      }
      ref.read(toastServiceProvider).success(context.t.album_cover_updated);
    } catch (error, stack) {
      handleError(error, stack: stack, description: 'Failed to update the album cover');
    }
  }
}
