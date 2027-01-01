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

    expect(find.text('Albums and sharing'), findsOneWidget);
    expect(find.text('Automatic albums'), findsOneWidget);
    expect(find.text('Search and selection'), findsOneWidget);
    expect(find.text('Dates and metadata'), findsOneWidget);
    expect(find.text('Fix photo dates'), findsOneWidget);
    expect(find.textContaining('scans filenames for dates'), findsOneWidget);

    await tester.scrollUntilVisible(find.text('Switch between PixelUnion servers'), 300);
    expect(find.text('Switch between PixelUnion servers'), findsOneWidget);
    expect(find.text('PixelUnion servers'), findsOneWidget);
  });
}
