import 'package:flutter/material.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:immich_mobile/data/store/person.dart';
import 'package:immich_mobile/domain/models/person.model.dart';
import 'package:immich_mobile/utils/person_avatar.dart';

class PersonCircleAvatar extends ConsumerWidget {
  const PersonCircleAvatar({super.key, required this.person, this.radius, this.maxRadius});

  final Person person;
  final double? radius;
  final double? maxRadius;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final featuredAssetId = ref.watch(personFeaturedPreviewProvider)[person.id];

    return CircleAvatar(
      radius: radius,
      maxRadius: maxRadius,
      backgroundImage: personAvatarImage(person, featuredAssetId: featuredAssetId),
      onBackgroundImageError: ignorePersonAvatarError,
    );
  }
}
