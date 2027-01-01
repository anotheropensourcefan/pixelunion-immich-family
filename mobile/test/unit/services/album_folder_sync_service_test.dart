import 'package:flutter_test/flutter_test.dart';
import 'package:immich_mobile/domain/services/album_folder_sync.service.dart';
import 'package:immich_mobile/domain/services/folder_album.service.dart';
import 'package:immich_mobile/domain/services/remote_album.service.dart';
import 'package:immich_mobile/infrastructure/repositories/local_album.repository.dart';
import 'package:mocktail/mocktail.dart';

import '../factories/local_album_factory.dart';
import '../factories/remote_album_factory.dart';
import '../factories/user_factory.dart';

class MockRemoteAlbumService extends Mock implements RemoteAlbumService {}

class MockLocalAlbumRepository extends Mock implements LocalAlbumRepository {}

class MockFolderAlbumService extends Mock implements FolderAlbumService {}

void main() {
  late MockRemoteAlbumService albumService;
  late MockLocalAlbumRepository localAlbumRepository;
  late MockFolderAlbumService folderAlbumService;
  late AlbumFolderSyncService sut;
  final owner = UserFactory.createDto(id: 'owner');
  final album = RemoteAlbumFactory.create(id: 'family', name: 'Family', ownerId: owner.id);
  final camera = LocalAlbumFactory.create(id: 'camera', name: 'Camera');

  setUpAll(() {
    registerFallbackValue(album);
    registerFallbackValue(camera);
    registerFallbackValue(owner);
  });

  setUp(() {
    albumService = MockRemoteAlbumService();
    localAlbumRepository = MockLocalAlbumRepository();
    folderAlbumService = MockFolderAlbumService();
    sut = AlbumFolderSyncService(albumService, localAlbumRepository, folderAlbumService, () => owner);
  });

  test('stores selected local folders in the hidden description and syncs them', () async {
    when(
      () => albumService.updateAlbum(album.id, description: any(named: 'description')),
    ).thenAnswer((invocation) async {
      return album.copyWith(description: invocation.namedArguments[#description] as String);
    });
    when(() => localAlbumRepository.getAll()).thenAnswer((_) async => [camera]);
    when(() => localAlbumRepository.linkRemoteAlbum(camera.id, album.id)).thenAnswer((_) async {});
    when(() => albumService.get(album.id)).thenAnswer(
      (_) async => album.copyWith(description: '--- sync : "Camera" ---'),
    );
    when(
      () => folderAlbumService.createFromLocalFolder(
        localAlbum: camera,
        owner: owner,
        targetAlbumId: album.id,
        cancelToken: any(named: 'cancelToken'),
      ),
    ).thenAnswer((_) async => FolderAlbumResult(album: album, addedCount: 1, localAssetCount: 1));

    await sut.setSyncFolders(album, ['Camera']);

    final description =
        verify(() => albumService.updateAlbum(album.id, description: captureAny(named: 'description'))).captured.single
            as String;
    expect(description, contains('--- sync : "Camera" ---'));
    verify(() => localAlbumRepository.linkRemoteAlbum(camera.id, album.id)).called(1);
    verify(
      () => folderAlbumService.createFromLocalFolder(
        localAlbum: camera,
        owner: owner,
        targetAlbumId: album.id,
        cancelToken: any(named: 'cancelToken'),
      ),
    ).called(1);
  });
}
