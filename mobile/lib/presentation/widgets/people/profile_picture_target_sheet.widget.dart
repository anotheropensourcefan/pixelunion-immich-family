import 'package:flutter/material.dart';
import 'package:immich_mobile/domain/models/person.model.dart';
import 'package:immich_mobile/extensions/string_extensions.dart';
import 'package:immich_mobile/generated/translations.g.dart';
import 'package:immich_mobile/presentation/widgets/people/person_circle_avatar.widget.dart';

sealed class ProfilePictureTarget {
  const ProfilePictureTarget();
}

final class UserProfilePictureTarget extends ProfilePictureTarget {
  const UserProfilePictureTarget();
}

final class AlbumCoverTarget extends ProfilePictureTarget {
  const AlbumCoverTarget();
}

final class PersonFeaturedPhotoTarget extends ProfilePictureTarget {
  const PersonFeaturedPhotoTarget(this.person);

  final Person person;
}

Future<ProfilePictureTarget?> showProfilePictureTargetSheet(
  BuildContext context, {
  required List<Person> people,
  bool canSetAlbumCover = false,
  bool canSetUserProfile = true,
}) {
  return showModalBottomSheet<ProfilePictureTarget>(
    context: context,
    isScrollControlled: true,
    builder: (context) => ProfilePictureTargetSheet(
      people: people,
      canSetAlbumCover: canSetAlbumCover,
      canSetUserProfile: canSetUserProfile,
    ),
  );
}

class ProfilePictureTargetSheet extends StatelessWidget {
  const ProfilePictureTargetSheet({
    super.key,
    required this.people,
    this.canSetAlbumCover = false,
    this.canSetUserProfile = true,
  });

  final List<Person> people;
  final bool canSetAlbumCover;
  final bool canSetUserProfile;

  @override
  Widget build(BuildContext context) {
    final textStyle = Theme.of(context).textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w600);
    final maxPeopleHeight = MediaQuery.sizeOf(context).height * 0.5;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (canSetUserProfile)
              ListTile(
                leading: const Icon(Icons.account_circle_outlined),
                title: Text(context.t.set_as_my_profile_picture, style: textStyle),
                onTap: () => Navigator.of(context).pop(const UserProfilePictureTarget()),
              ),
            if (canSetAlbumCover)
              ListTile(
                leading: const Icon(Icons.image_outlined),
                title: Text(context.t.set_as_album_cover, style: textStyle),
                onTap: () => Navigator.of(context).pop(const AlbumCoverTarget()),
              ),
            if (people.isNotEmpty) ...[
              const Divider(),
              ConstrainedBox(
                constraints: BoxConstraints(maxHeight: maxPeopleHeight),
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: people.length,
                  itemBuilder: (context, index) {
                    final person = people[index];
                    return ListTile(
                      leading: PersonCircleAvatar(person: person),
                      title: Text(person.name.nullIfEmpty ?? context.t.no_name, style: textStyle),
                      onTap: () => Navigator.of(context).pop(PersonFeaturedPhotoTarget(person)),
                    );
                  },
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
