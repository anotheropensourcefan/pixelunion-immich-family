import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:immich_mobile/models/search/search_filter.model.dart';
import 'package:immich_mobile/widgets/search/search_filter/album_picker.dart';
import 'package:mocktail/mocktail.dart';

import '../../../unit/factories/remote_album_factory.dart';
import '../../../unit/presentation/presentation_context.dart';

void main() {
  late PresentationContext context;

  setUp(() async => context = await PresentationContext.create());

  tearDown(() async => context.dispose());

  testWidgets('lists albums and reports a multi-selection', (tester) async {
    final vacances = RemoteAlbumFactory.create(id: 'album-1', name: 'Vacances', assetCount: 4);
    final famille = RemoteAlbumFactory.create(id: 'album-2', name: 'Famille', assetCount: 2);
    when(context.service.album.getAll).thenAnswer((_) async => [vacances, famille]);

    var selected = <SearchAlbumSelection>{};
    await tester.pumpTestWidget(
      context,
      SizedBox(height: 600, child: AlbumPicker(onSelect: (value) => selected = value)),
    );

    expect(find.text('Famille'), findsOneWidget);
    expect(find.text('Vacances'), findsOneWidget);

    await tester.tap(find.text('Vacances'));
    await tester.pump();
    await tester.tap(find.text('Famille'));
    await tester.pump();

    expect(selected.map((selection) => selection.album.id), unorderedEquals(['album-1', 'album-2']));
  });

  testWidgets('filters the album list by name', (tester) async {
    when(context.service.album.getAll).thenAnswer(
      (_) async => [
        RemoteAlbumFactory.create(id: 'album-1', name: 'Vacances'),
        RemoteAlbumFactory.create(id: 'album-2', name: 'Famille'),
      ],
    );

    await tester.pumpTestWidget(context, SizedBox(height: 600, child: AlbumPicker(onSelect: (_) {})));

    await tester.enterText(find.byType(TextField), 'vac');
    await tester.pump();

    expect(find.text('Vacances'), findsOneWidget);
    expect(find.text('Famille'), findsNothing);
  });
}
