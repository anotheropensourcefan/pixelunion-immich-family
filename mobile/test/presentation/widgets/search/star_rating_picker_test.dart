import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:immich_mobile/models/search/search_filter.model.dart';
import 'package:immich_mobile/widgets/search/search_filter/star_rating_picker.dart';

import '../../../unit/presentation/presentation_context.dart';

void main() {
  late PresentationContext context;

  setUp(() async => context = await PresentationContext.create());

  tearDown(() async => context.dispose());

  testWidgets('uses stars and lets several of -, =, and + be selected', (tester) async {
    var selected = const SearchRatingFilter();
    await tester.pumpTestWidget(
      context,
      StarRatingPicker(onSelect: (value) => selected = value),
    );

    expect(find.byKey(const Key('star_3')), findsOneWidget);
    expect(find.text('3 stars'), findsNothing);

    await tester.tap(find.byKey(const Key('star_3')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('rating_compare_greater')));
    await tester.pump();

    expect(selected.rating.unwrapOrNull, 3);
    expect(selected.effectiveCompares, {SearchRatingCompare.equal, SearchRatingCompare.greater});

    await tester.tap(find.byKey(const Key('star_rating_favorite')));
    await tester.pump();
    expect(selected.favorite, SearchDisplayMode.include);
  });
}
