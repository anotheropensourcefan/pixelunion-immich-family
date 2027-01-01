import 'package:flutter_test/flutter_test.dart';
import 'package:immich_mobile/domain/models/people_sort.dart';
import 'package:immich_mobile/infrastructure/repositories/settings.repository.dart';
import 'package:immich_mobile/presentation/widgets/people/people_sort_button.widget.dart';

import '../../unit/presentation/presentation_context.dart';

void main() {
  late PresentationContext context;

  setUp(() async => context = await PresentationContext.create());

  tearDown(() async => context.dispose());

  testWidgets('offers next birthday, newest photo, and item count', (tester) async {
    await tester.pumpTestWidget(context, const PeopleSortButton());

    expect(find.text('Item count'), findsOneWidget);

    await tester.tap(find.text('Item count'));
    await tester.pumpAndSettle();

    expect(find.text('Next birthday'), findsOneWidget);
    expect(find.text('Newest photo'), findsOneWidget);
    expect(find.text('Item count'), findsWidgets);

    await tester.tap(find.text('Next birthday'));
    await tester.pumpAndSettle();

    expect(SettingsRepository.instance.appConfig.library.peopleSortMode, PeopleSortMode.nextBirthday);
    expect(find.text('Next birthday'), findsOneWidget);
  });
}
