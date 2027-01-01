import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:immich_mobile/constants/enums.dart';
import 'package:immich_mobile/domain/models/album/album.model.dart';
import 'package:immich_mobile/domain/models/asset/base_asset.model.dart';
import 'package:immich_mobile/domain/services/companion_album.service.dart';
import 'package:immich_mobile/models/albums/album_search.model.dart';
import 'package:immich_mobile/models/auto_album/auto_album.model.dart';
import 'package:immich_mobile/models/folder/recursive_folder.model.dart';
import 'package:immich_mobile/models/folder/root_folder.model.dart';
import 'package:immich_mobile/pages/library/folder/folder.page.dart';
import 'package:immich_mobile/providers/album/album_sort_by_options.provider.dart';
import 'package:immich_mobile/providers/folder.provider.dart';
import 'package:immich_mobile/providers/infrastructure/auto_album.provider.dart';
import 'package:immich_mobile/providers/infrastructure/companion_album.provider.dart';
import 'package:immich_mobile/providers/infrastructure/readonly_mode.provider.dart';
import 'package:immich_mobile/services/folder.service.dart';
import 'package:mocktail/mocktail.dart';

import '../../unit/presentation/presentation_context.dart';

class MockFolderService extends Mock implements FolderService {}

class MockCompanionAlbumService extends Mock implements CompanionAlbumService {}

class TestReadOnlyModeNotifier extends ReadOnlyModeNotifier {
  @override
  bool build() => true;
}

class TestAutoAlbumNotifier extends AutoAlbumNotifier {
  @override
  Map<String, AutoAlbumRecord> build() => const {};
}

class TestFolderStructureNotifier extends FolderStructureNotifier {
  TestFolderStructureNotifier(RootFolder root) : super(MockFolderService()) {
    state = AsyncData(root);
  }

  @override
  Future<void> fetchFolders(SortOrder order) async {}
}

class TestFolderRenderListNotifier extends FolderRenderListNotifier {
  TestFolderRenderListNotifier(RootFolder folder, List<RemoteAssetExif> assets) : super(MockFolderService(), folder) {
    state = AsyncData(assets);
  }

  @override
  Future<void> fetchAssets(SortOrder order) async {}
}

RemoteAssetExif _photo(String id, String name) {
  return RemoteAssetExif(
    id: id,
    name: name,
    ownerId: 'owner',
    checksum: 'checksum-$id',
    type: AssetType.image,
    createdAt: DateTime(2024, 1, 1),
    updatedAt: DateTime(2024, 1, 2),
    isEdited: false,
  );
}

void main() {
  late PresentationContext context;
  late MockCompanionAlbumService companionAlbumService;

  setUpAll(() {
    registerFallbackValue(AlbumSortMode.mostRecent);
    registerFallbackValue(QuickFilterMode.all);
    registerFallbackValue(const AlbumAccessIndex({}));
    registerFallbackValue(<RemoteAlbum>[]);
  });

  setUp(() async {
    context = await PresentationContext.create();
    companionAlbumService = MockCompanionAlbumService();
    when(companionAlbumService.syncExisting).thenAnswer((_) async {});
    when(() => context.service.album.service.getAlbumAccessIndex()).thenAnswer((_) async => const AlbumAccessIndex({}));
    when(
      () => context.service.album.service.sortAlbums(any(), any(), isReverse: any(named: 'isReverse')),
    ).thenAnswer((invocation) async => invocation.positionalArguments.first as List<RemoteAlbum>);
    when(
      () => context.service.album.service.searchAlbums(any(), any(), any(), any(), any(), any(), any()),
    ).thenAnswer((invocation) => invocation.positionalArguments.first as List<RemoteAlbum>);
  });

  tearDown(() async => context.dispose());

  final photos = [_photo('folder-photo-1', 'one.jpg'), _photo('folder-photo-2', 'two.jpg')];
  final folder = const RecursiveFolder(name: 'Vacation', path: '/library/vacation', subfolders: []);
  final root = RootFolder(path: '/', subfolders: [folder]);

  List<Override> overrides({bool readonly = false}) => [
    companionAlbumServiceProvider.overrideWithValue(companionAlbumService),
    autoAlbumProvider.overrideWith(TestAutoAlbumNotifier.new),
    folderStructureProvider.overrideWith((ref) => TestFolderStructureNotifier(root)),
    folderRenderListProvider.overrideWith((ref, current) => TestFolderRenderListNotifier(current, photos)),
    if (readonly) readonlyModeProvider.overrideWith(TestReadOnlyModeNotifier.new),
  ];

  testWidgets('shows Select all on the current folder photo view', (tester) async {
    await tester.pumpTestWidget(context, FolderPage(folder: folder), overrides: overrides());
    await tester.pumpAndSettle();

    expect(find.text('Select all'), findsOneWidget);

    await tester.tap(find.text('Select all'));
    await tester.pumpAndSettle();

    expect(find.text('Deselect All'), findsOneWidget);
    expect(find.text('2 selected'), findsOneWidget);
  });

  testWidgets('hides Select all in readonly mode', (tester) async {
    await tester.pumpTestWidget(context, FolderPage(folder: folder), overrides: overrides(readonly: true));
    await tester.pumpAndSettle();

    expect(find.text('Select all'), findsNothing);
    expect(find.text('Deselect All'), findsNothing);
  });
}
