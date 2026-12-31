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

final class PersonFeaturedPhotoTarget extends ProfilePictureTarget {
  const PersonFeaturedPhotoTarget(this.person);

  final Person person;
}

Future<ProfilePictureTarget?> showProfilePictureTargetSheet(BuildContext context, {required List<Person> people}) {
  return showModalBottomSheet<ProfilePictureTarget>(
    context: context,
    isScrollControlled: true,
    builder: (context) => ProfilePictureTargetSheet(people: people),
  );
}

class ProfilePictureTargetSheet extends StatelessWidget {
  const ProfilePictureTargetSheet({super.key, required this.people});

  final List<Person> people;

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
            ListTile(
              leading: const Icon(Icons.account_circle_outlined),
              title: Text(context.t.set_profile_picture, style: textStyle),
              onTap: () => Navigator.of(context).pop(const UserProfilePictureTarget()),
            ),
            const Divider(),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(context.t.select_person, style: Theme.of(context).textTheme.labelLarge),
              ),
            ),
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
                    subtitle: Text(context.t.set_as_featured_photo),
                    onTap: () => Navigator.of(context).pop(PersonFeaturedPhotoTarget(person)),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
