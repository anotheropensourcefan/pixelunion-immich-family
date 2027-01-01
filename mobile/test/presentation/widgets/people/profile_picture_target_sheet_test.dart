import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:immich_mobile/domain/models/person.model.dart';
import 'package:immich_mobile/presentation/widgets/people/profile_picture_target_sheet.widget.dart';

import '../../../unit/presentation/presentation_context.dart';

void main() {
  late PresentationContext context;

  setUp(() async {
    context = await PresentationContext.create();
  });

  tearDown(() async {
    await context.dispose();
  });

  const alice = Person(id: 'person-alice', name: 'Alice');
  const bob = Person(id: 'person-bob', name: 'Bob');

  testWidgets('lists my profile picture, album cover, and faces from this photo', (tester) async {
    await tester.pumpTestWidget(
      context,
      const ProfilePictureTargetSheet(people: [alice, bob], canSetAlbumCover: true),
      expectSettle: false,
    );
    await tester.pump();

    expect(find.text('Set as my profile picture'), findsOneWidget);
    expect(find.text('Set as album cover'), findsOneWidget);
    expect(find.text('Alice'), findsOneWidget);
    expect(find.text('Bob'), findsOneWidget);
    expect(find.text('Carol'), findsNothing);
  });

  testWidgets('lists faces even when profile picture and album cover are unavailable', (tester) async {
    await tester.pumpTestWidget(
      context,
      const ProfilePictureTargetSheet(
        people: [alice, bob],
        canSetUserProfile: false,
        canSetAlbumCover: false,
      ),
      expectSettle: false,
    );
    await tester.pump();

    expect(find.text('Set as my profile picture'), findsNothing);
    expect(find.text('Set as album cover'), findsNothing);
    expect(find.text('Alice'), findsOneWidget);
    expect(find.text('Bob'), findsOneWidget);
  });

  testWidgets('hides album cover when that option is not available', (tester) async {
    await tester.pumpTestWidget(
      context,
      const ProfilePictureTargetSheet(people: [alice]),
      expectSettle: false,
    );
    await tester.pump();

    expect(find.text('Set as my profile picture'), findsOneWidget);
    expect(find.text('Set as album cover'), findsNothing);
    expect(find.text('Alice'), findsOneWidget);
  });

  testWidgets('returns the signed-in user target', (tester) async {
    ProfilePictureTarget? selected;

    await tester.pumpTestWidget(
      context,
      Builder(
        builder: (context) => TextButton(
          onPressed: () async {
            selected = await showProfilePictureTargetSheet(context, people: const [alice]);
          },
          child: const Text('open'),
        ),
      ),
    );

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Set as my profile picture'));
    await tester.pumpAndSettle();

    expect(selected, isA<UserProfilePictureTarget>());
  });

  testWidgets('returns the album cover target', (tester) async {
    ProfilePictureTarget? selected;

    await tester.pumpTestWidget(
      context,
      Builder(
        builder: (context) => TextButton(
          onPressed: () async {
            selected = await showProfilePictureTargetSheet(
              context,
              people: const [alice],
              canSetAlbumCover: true,
            );
          },
          child: const Text('open'),
        ),
      ),
    );

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Set as album cover'));
    await tester.pumpAndSettle();

    expect(selected, isA<AlbumCoverTarget>());
  });

  testWidgets('returns the chosen person from this photo', (tester) async {
    ProfilePictureTarget? selected;

    await tester.pumpTestWidget(
      context,
      Builder(
        builder: (context) => TextButton(
          onPressed: () async {
            selected = await showProfilePictureTargetSheet(context, people: const [alice, bob]);
          },
          child: const Text('open'),
        ),
      ),
    );

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Bob'));
    await tester.pumpAndSettle();

    expect(selected, isA<PersonFeaturedPhotoTarget>());
    expect((selected! as PersonFeaturedPhotoTarget).person.id, bob.id);
  });
}
