import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:immich_mobile/domain/models/album/local_album.model.dart';
import 'package:immich_mobile/domain/models/album/local_album_sort.dart';
import 'package:immich_mobile/domain/models/asset/base_asset.model.dart';
import 'package:immich_mobile/infrastructure/repositories/settings.repository.dart';
import 'package:immich_mobile/presentation/pages/local_album.page.dart';
import 'package:immich_mobile/providers/infrastructure/album.provider.dart';
import 'package:immich_mobile/providers/infrastructure/readonly_mode.provider.dart';

import '../../unit/factories/local_album_factory.dart';
import '../../unit/presentation/presentation_context.dart';

class TestReadOnlyModeNotifier extends ReadOnlyModeNotifier {
  @override
  bool build() => true;
}

void main() {
  late PresentationContext context;

  setUp(() async => context = await PresentationContext.create());

  tearDown(() async => context.dispose());

  final albums = [
    LocalAlbumFactory.create(id: 'camera', name: 'Camera', assetCount: 12),
    LocalAlbumFactory.create(id: 'downloads', name: 'Download', assetCount: 4),
  ];

  Future<void> pumpPage(WidgetTester tester, {bool readonly = false}) {
    return tester.pumpTestWidget(
      context,
      const LocalAlbumsPage(),
      overrides: [
        localAlbumProvider.overrideWith((ref) => Stream<List<LocalAlbum>>.value(albums)),
        localAlbumThumbnailProvider.overrideWith((ref, albumId) async => null),
        if (readonly) readonlyModeProvider.overrideWith(TestReadOnlyModeNotifier.new),
      ],
    );
  }

  testWidgets('shows sort by and import as album on On this device', (tester) async {
    await pumpPage(tester);

    expect(find.text('Newest photo'), findsOneWidget);
    expect(find.byTooltip('Import as album'), findsNWidgets(2));
    expect(find.text('Camera'), findsOneWidget);
  });

  testWidgets('hides import as album in readonly mode', (tester) async {
    await pumpPage(tester, readonly: true);

    expect(find.text('Newest photo'), findsOneWidget);
    expect(find.byTooltip('Import as album'), findsNothing);
    expect(find.byIcon(Icons.create_new_folder_outlined), findsNothing);
  });

  testWidgets('offers folder name, item count, newest photo, and reverse order', (tester) async {
    await pumpPage(tester);

    await tester.tap(find.text('Newest photo'));
    await tester.pumpAndSettle();

    expect(find.text('Folder name'), findsOneWidget);
    expect(find.text('Item count'), findsOneWidget);
    expect(find.text('Newest photo'), findsWidgets);

    await tester.tap(find.text('Folder name'));
    await tester.pumpAndSettle();

    expect(find.text('Folder name'), findsOneWidget);
    expect(SettingsRepository.instance.appConfig.album.localSortMode, LocalAlbumSortMode.name);
    expect(SettingsRepository.instance.appConfig.album.localIsReverse, isFalse);

    await tester.tap(find.text('Folder name'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(MenuItemButton, 'Folder name'));
    await tester.pumpAndSettle();

    expect(SettingsRepository.instance.appConfig.album.localIsReverse, isTrue);
  });
}
