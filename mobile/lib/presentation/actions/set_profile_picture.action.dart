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
import 'package:immich_mobile/providers/infrastructure/sync.provider.dart';
import 'package:immich_mobile/providers/infrastructure/toast.provider.dart';
import 'package:immich_mobile/routing/router.dart';
import 'package:immich_mobile/utils/error_handler.dart';

@visibleForTesting
List<Person> identifiedPeopleInPhoto(Iterable<Person> people) => [
  for (final person in people)
    if (person.name.trim().isNotEmpty) person,
];

class SetProfilePictureAction extends ActionBuilder {
  final BaseAsset asset;

  const SetProfilePictureAction({required this.asset});

  @override
  ActionItem create(BuildContext context, WidgetRef ref) => ActionItem(
    icon: Icons.account_circle_outlined,
    label: context.t.set_as_profile_picture,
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

    final identifiedPeople = identifiedPeopleInPhoto(people);

    if (!context.mounted) {
      return;
    }

    if (identifiedPeople.isEmpty) {
      unawaited(context.pushRoute(ProfilePictureCropRoute(asset: asset)));
      return;
    }

    final choice = await showProfilePictureTargetSheet(context, people: identifiedPeople);
    if (choice == null || !context.mounted) {
      return;
    }

    switch (choice) {
      case UserProfilePictureTarget():
        unawaited(context.pushRoute(ProfilePictureCropRoute(asset: asset)));
      case PersonFeaturedPhotoTarget(:final person):
        await _setPersonFeaturedPhoto(context, ref, person: person, assetId: remoteId);
    }
  }

  Future<void> _setPersonFeaturedPhoto(
    BuildContext context,
    WidgetRef ref, {
    required Person person,
    required String assetId,
  }) async {
    try {
      await ref.read(Store.people).updateFeatureFace(person.id, assetId);
      unawaited(_syncAfterFeaturedPhoto(ref));
      if (!context.mounted) {
        return;
      }
      ref.read(toastServiceProvider).success(context.t.feature_photo_updated);
    } catch (error, stack) {
      handleError(error, stack: stack, description: 'Failed to set featured photo');
    }
  }
}

Future<void> _syncAfterFeaturedPhoto(WidgetRef ref) async {
  try {
    await ref.read(syncStreamServiceProvider).sync();
  } catch (_) {
    // The featured photo is already saved; a later sync will refresh people.
  }
}
