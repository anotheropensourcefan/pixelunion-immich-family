import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:immich_mobile/data/store.dart';
import 'package:immich_mobile/domain/models/person.model.dart';
import 'package:immich_mobile/domain/models/user.model.dart';
import 'package:immich_mobile/presentation/pages/search/search.page.dart';
import 'package:immich_mobile/presentation/pages/user_selection.page.dart';
import 'package:immich_mobile/providers/server_info.provider.dart';
import 'package:immich_mobile/widgets/search/search_filter/album_picker.dart';
import 'package:immich_mobile/widgets/search/search_filter/people_picker.dart';
import 'package:immich_mobile/widgets/search/search_filter/search_i_am_role_picker.dart';
import 'package:immich_mobile/widgets/search/search_filter/search_shared_with_picker.dart';
import 'package:mocktail/mocktail.dart';

import '../../unit/factories/remote_album_factory.dart';
import '../../unit/presentation/presentation_context.dart';

/// Server info whose features arrive after the page is built, like on a slow or late connection
class DelayedServerInfoNotifier extends ServerInfoNotifier {
  DelayedServerInfoNotifier(super.serverInfoService);

  void enableSmartSearch() => state = state.copyWith(serverFeatures: state.serverFeatures.copyWith(smartSearch: true));
}

void main() {
  late PresentationContext context;

  setUp(() async => context = await PresentationContext.create());

  tearDown(() async => context.dispose());

  final contextSearchIcon = find.byIcon(Icons.image_search_rounded);
  final filenameSearchIcon = find.byIcon(Icons.abc_rounded);

  Future<DelayedServerInfoNotifier> pumpSearchPage(WidgetTester tester) async {
    final serverInfo = DelayedServerInfoNotifier(context.service.serverInfo);
    await tester.pumpTestWidget(
      context,
      const SearchPage(),
      overrides: [
        serverInfoProvider.overrideWith((ref) => serverInfo),
        Store.people.all().overrideWith((ref) => Stream<List<Person>>.value(const [])),
      ],
    );
    return serverInfo;
  }

  testWidgets('uses context search once smart search is reported by the server', (tester) async {
    final serverInfo = await pumpSearchPage(tester);
    expect(filenameSearchIcon, findsOneWidget);

    serverInfo.enableSmartSearch();
    await tester.pumpAndSettle();

    expect(contextSearchIcon, findsOneWidget);
    expect(filenameSearchIcon, findsNothing);
  });

  testWidgets('keeps the search type selected by the user', (tester) async {
    final serverInfo = await pumpSearchPage(tester);

    await tester.tap(find.byIcon(Icons.more_vert_rounded));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.text_snippet_outlined));
    await tester.pumpAndSettle();

    serverInfo.enableSmartSearch();
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.text_snippet_outlined), findsOneWidget);
    expect(contextSearchIcon, findsNothing);
  });

  testWidgets('shows people, albums, and star rating filters together', (tester) async {
    await pumpSearchPage(tester);

    expect(find.text('People'), findsOneWidget);
    expect(find.byKey(const Key('albums_chip')), findsOneWidget);
    expect(find.byKey(const Key('shared_with_chip')), findsOneWidget);
    expect(find.byKey(const Key('i_am_chip')), findsOneWidget);
    await tester.dragUntilVisible(
      find.byKey(const Key('star_rating_chip')),
      find.byKey(const Key('search_filter_chip_list')),
      const Offset(-240, 0),
    );
    expect(find.byKey(const Key('star_rating_chip')), findsOneWidget);
    expect(find.text('Display Options'), findsNothing);
  });

  testWidgets('opens the shared with picker with me and people', (tester) async {
    await tester.pumpTestWidget(
      context,
      const SearchPage(),
      overrides: [
        serverInfoProvider.overrideWith((ref) => DelayedServerInfoNotifier(context.service.serverInfo)),
        Store.people.all().overrideWith((ref) => Stream<List<Person>>.value(const [])),
        usersProvider.overrideWith(
          (ref) async => [
            UserDto(
              id: 'user-papa',
              name: 'Papa',
              email: 'papa@example.com',
              profileChangedAt: DateTime(2024),
              avatarColor: AvatarColor.primary,
            ),
          ],
        ),
      ],
    );

    await tester.ensureVisible(find.byKey(const Key('shared_with_chip')));
    await tester.tap(find.byKey(const Key('shared_with_chip')));
    await tester.pumpAndSettle();

    expect(find.text('Shared with'), findsWidgets);
    expect(find.descendant(of: find.byType(SearchSharedWithPicker), matching: find.text('Me')), findsOneWidget);
    expect(find.text('Papa'), findsOneWidget);
  });

  testWidgets('opens the I am picker with owner, editor, and viewer', (tester) async {
    await pumpSearchPage(tester);

    await tester.ensureVisible(find.byKey(const Key('i_am_chip')));
    await tester.tap(find.byKey(const Key('i_am_chip')));
    await tester.pumpAndSettle();

    expect(find.byType(SearchIAmRolePicker), findsOneWidget);
    expect(find.descendant(of: find.byType(SearchIAmRolePicker), matching: find.text('Owner')), findsOneWidget);
    expect(find.descendant(of: find.byType(SearchIAmRolePicker), matching: find.text('Editor')), findsOneWidget);
    expect(find.descendant(of: find.byType(SearchIAmRolePicker), matching: find.text('Viewer')), findsOneWidget);
    expect(find.descendant(of: find.byType(SearchIAmRolePicker), matching: find.text('Include')), findsOneWidget);
    expect(find.descendant(of: find.byType(SearchIAmRolePicker), matching: find.text('Exclude')), findsOneWidget);
  });

  testWidgets('opens the album picker from the albums chip', (tester) async {
    when(
      context.service.album.getAll,
    ).thenAnswer((_) async => [RemoteAlbumFactory.create(id: 'album-1', name: 'Vacances')]);
    await pumpSearchPage(tester);

    await tester.tap(find.byKey(const Key('albums_chip')));
    await tester.pumpAndSettle();

    expect(find.text('Select albums'), findsOneWidget);
    expect(find.text('Vacances'), findsOneWidget);
    expect(find.descendant(of: find.byType(AlbumPicker), matching: find.text('Include')), findsOneWidget);
    expect(find.descendant(of: find.byType(AlbumPicker), matching: find.text('Exclude')), findsOneWidget);
    expect(find.byKey(const Key('album_in_album')), findsOneWidget);
    expect(find.text('In an album'), findsOneWidget);
  });

  testWidgets('opens the people picker with only-this and no-person options', (tester) async {
    await pumpSearchPage(tester);

    await tester.tap(find.text('People'));
    await tester.pumpAndSettle();

    expect(find.text('Select people'), findsOneWidget);
    expect(find.descendant(of: find.byType(PeoplePicker), matching: find.text('Include')), findsOneWidget);
    expect(find.descendant(of: find.byType(PeoplePicker), matching: find.text('Exclude')), findsOneWidget);
    expect(find.byKey(const Key('only_this_person')), findsOneWidget);
    expect(find.byKey(const Key('no_people')), findsOneWidget);
  });
}
