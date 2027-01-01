import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:immich_mobile/domain/models/family_whats_new.model.dart';
import 'package:immich_mobile/domain/models/feature_message.model.dart';
import 'package:immich_mobile/presentation/pages/feature_message/whats_new.page.dart';

import '../../unit/presentation/presentation_context.dart';

void main() {
  late PresentationContext context;

  setUp(() async {
    context = await PresentationContext.create();
  });

  tearDown(() async {
    await context.dispose();
  });

  test('PU Family catalog lists every family feature group', () {
    expect(familyWhatsNewGroups, hasLength(6));
    expect(familyWhatsNewGroups.expand((group) => group.items), hasLength(19));
  });

  testWidgets('PixelUnion tab keeps the existing highlights', (tester) async {
    await tester.pumpTestWidget(context, const WhatsNewPage());

    expect(find.text("What's new"), findsOneWidget);
    expect(find.text('PixelUnion'), findsOneWidget);
    expect(find.text('PU Family'), findsOneWidget);
    expect(find.text('Slideshow'), findsOneWidget);
    expect(visibleFeatureMessageHighlights, isNotEmpty);
  });

  testWidgets('PU Family tab lists family features including Fix photo dates', (tester) async {
    await tester.pumpTestWidget(context, const WhatsNewPage());

    await tester.tap(find.text('PU Family'));
    await tester.pumpAndSettle();

    final familyList = find.descendant(
      of: find.byKey(const Key('whats-new-family-list')),
      matching: find.byType(Scrollable),
    );

    Future<void> expectOnFamilyList(Finder finder) async {
      await tester.scrollUntilVisible(finder, 200, scrollable: familyList);
      expect(finder, findsOneWidget);
    }

    await expectOnFamilyList(find.text('Albums and sharing'));
    await expectOnFamilyList(find.text('Automatic albums'));
    await expectOnFamilyList(find.text('Search and selection'));
    await expectOnFamilyList(find.text('Dates and metadata'));
    await expectOnFamilyList(find.text('Fix photo dates'));
    await expectOnFamilyList(find.textContaining('scans filenames for dates'));
    await expectOnFamilyList(find.text('Switch between PixelUnion servers'));
    await expectOnFamilyList(find.text('PixelUnion servers'));
  });
}
