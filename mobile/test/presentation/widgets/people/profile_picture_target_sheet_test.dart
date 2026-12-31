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

  testWidgets('lists the signed-in user and only the people from this photo', (tester) async {
    await tester.pumpTestWidget(
      context,
      const ProfilePictureTargetSheet(people: [alice, bob]),
      expectSettle: false,
    );
    await tester.pump();

    expect(find.text('Set profile picture'), findsOneWidget);
    expect(find.text('Select person'), findsOneWidget);
    expect(find.text('Alice'), findsOneWidget);
    expect(find.text('Bob'), findsOneWidget);
    expect(find.text('Carol'), findsNothing);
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
    await tester.tap(find.text('Set profile picture'));
    await tester.pumpAndSettle();

    expect(selected, isA<UserProfilePictureTarget>());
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
