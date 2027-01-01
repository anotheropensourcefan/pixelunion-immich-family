import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:immich_mobile/domain/models/pixelunion_family_release.model.dart';
import 'package:immich_mobile/presentation/pages/update_pixelunion_family.page.dart';
import 'package:immich_mobile/providers/pixelunion_family_release.provider.dart';

import '../../unit/presentation/presentation_context.dart';

void main() {
  late PresentationContext context;

  setUp(() async {
    context = await PresentationContext.create();
  });

  tearDown(() async {
    await context.dispose();
  });

  testWidgets('shows a clear empty state when GitHub has no release', (tester) async {
    await tester.pumpTestWidget(
      context,
      const UpdatePixelUnionFamilyPage(),
      overrides: [pixelUnionFamilyLatestReleaseProvider.overrideWith((ref) async => null)],
    );

    expect(find.text('No release is available yet'), findsOneWidget);
    expect(find.text('PixelUnion Family has not published a GitHub release. Check again later.'), findsOneWidget);
    expect(find.text('Download'), findsNothing);
  });

  testWidgets('shows release notes and a Download button', (tester) async {
    await tester.pumpTestWidget(
      context,
      const UpdatePixelUnionFamilyPage(),
      overrides: [
        pixelUnionFamilyLatestReleaseProvider.overrideWith(
          (ref) async => const PixelUnionFamilyRelease(
            tagName: 'v3.4.3-pu4-f7',
            name: 'PixelUnion Family f7',
            body: 'Fixes photo loading and adds family settings.',
            htmlUrl: 'https://github.com/anotheropensourcefan/pixelunion-immich-family/releases/tag/v3.4.3-pu4-f7',
          ),
        ),
      ],
    );

    expect(find.text('PixelUnion Family f7'), findsOneWidget);
    expect(find.text('Fixes photo loading and adds family settings.'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Download'), findsOneWidget);
  });

  testWidgets('shows an error state when the GitHub lookup fails', (tester) async {
    await tester.pumpTestWidget(
      context,
      const UpdatePixelUnionFamilyPage(),
      overrides: [
        pixelUnionFamilyLatestReleaseProvider.overrideWith((ref) async => throw Exception('network')),
      ],
    );

    expect(find.text('Could not look up a PixelUnion Family release'), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);
  });
}
