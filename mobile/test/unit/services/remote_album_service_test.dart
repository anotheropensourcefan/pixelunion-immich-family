import 'package:flutter_test/flutter_test.dart';
import 'package:immich_mobile/domain/models/album/album.model.dart';
import 'package:immich_mobile/domain/services/remote_album.service.dart';
import 'package:immich_mobile/models/albums/album_search.model.dart';
import 'package:mocktail/mocktail.dart';

import '../../service.mocks.dart';
import '../factories/remote_album_factory.dart';
import '../factories/user_factory.dart';
import '../mocks.dart';

void main() {
  late RemoteAlbumService sut;
  final mocks = RepositoryMocks();

  setUpAll(() {
    registerFallbackValue(<String>[]);
  });

  setUp(() {
    sut = RemoteAlbumService(mocks.remoteAlbum, mocks.albumApi, MockForegroundUploadService());
  });

  tearDown(() {
    mocks.resetAll();
  });

  group('RemoteAlbumService', () {
    group('removeAssets', () {
      test('persists only the assets the server actually removed, not the whole request', () async {
        const albumId = 'album-1';
        const requested = ['asset-1', 'asset-2', 'asset-3'];
        const removed = ['asset-1', 'asset-3'];

        // The server rejected 'asset-2'
        when(
          () => mocks.albumApi.removeAssets(albumId, requested),
        ).thenAnswer((_) async => (removed: removed, failed: ['asset-2']));
        when(() => mocks.remoteAlbum.removeAssets(albumId, any())).thenAnswer((_) async {});

        final count = await sut.removeAssets(albumId: albumId, assetIds: requested);

        final persisted =
            verify(() => mocks.remoteAlbum.removeAssets(albumId, captureAny())).captured.single as List<String>;
        expect(persisted, removed);
        expect(persisted, isNot(contains('asset-2')));

        expect(count, removed.length);
      });
    });

    group('searchAlbums', () {
      final owner = UserFactory.createDto(id: 'owner');
      final editor = UserFactory.createDto(id: 'editor');
      final viewer = UserFactory.createDto(id: 'viewer');
      final other = UserFactory.createDto(id: 'other');

      final ownedAlbum = RemoteAlbumFactory.create(id: 'owned', ownerId: owner.id, name: 'Owned album');
      final editorAlbum = RemoteAlbumFactory.create(id: 'editor-album', ownerId: other.id, name: 'Editor album');
      final viewerAlbum = RemoteAlbumFactory.create(id: 'viewer-album', ownerId: other.id, name: 'Viewer album');
      final albums = [ownedAlbum, editorAlbum, viewerAlbum];
      final access = AlbumAccessIndex({
        ownedAlbum.id: [
          AlbumMember(user: owner, role: AlbumUserRole.owner),
          AlbumMember(user: other, role: AlbumUserRole.editor),
        ],
        editorAlbum.id: [
          AlbumMember(user: other, role: AlbumUserRole.owner),
          AlbumMember(user: editor, role: AlbumUserRole.editor),
        ],
        viewerAlbum.id: [
          AlbumMember(user: other, role: AlbumUserRole.owner),
          AlbumMember(user: viewer, role: AlbumUserRole.viewer),
        ],
      });

      test('filters albums where the current user is editor', () {
        final result = sut.searchAlbums(albums, '', editor.id, QuickFilterMode.editor, access);

        expect(result.map((album) => album.id), [editorAlbum.id]);
      });

      test('filters albums where the current user is viewer', () {
        final result = sut.searchAlbums(albums, '', viewer.id, QuickFilterMode.viewer, access);

        expect(result.map((album) => album.id), [viewerAlbum.id]);
      });

      test('filters albums shared with a selected person', () {
        final result = sut.searchAlbums(albums, '', owner.id, QuickFilterMode.sharedWithPerson, access, other.id);

        expect(result.map((album) => album.id), [ownedAlbum.id, editorAlbum.id, viewerAlbum.id]);
      });
    });
  });
}
