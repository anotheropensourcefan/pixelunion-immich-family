import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:immich_mobile/domain/models/asset/base_asset.model.dart';
import 'package:immich_mobile/domain/services/folder_album.service.dart';
import 'package:immich_mobile/domain/services/remote_album.service.dart';
import 'package:immich_mobile/domain/services/sync_linked_album.service.dart';
import 'package:immich_mobile/platform/native_sync_api.g.dart';
import 'package:immich_mobile/services/foreground_upload.service.dart';
import 'package:mocktail/mocktail.dart';

import '../../service.mocks.dart';
import '../factories/local_album_factory.dart';
import '../factories/local_asset_factory.dart';
import '../factories/remote_album_factory.dart';
import '../factories/user_factory.dart';
import '../mocks.dart';

class MockSyncLinkedAlbumService extends Mock implements SyncLinkedAlbumService {}

void main() {
  late FolderAlbumService sut;
  late MockSyncLinkedAlbumService syncLinkedAlbumService;
  late MockRemoteAlbumService remoteAlbumService;
  final mocks = RepositoryMocks();

  final owner = UserFactory.createDto(id: 'user-1');
  final localAlbum = LocalAlbumFactory.create(id: 'local-1', name: 'Vacances');
  final remoteAlbum = RemoteAlbumFactory.create(id: 'remote-1', name: 'Vacances', ownerId: owner.id);

  setUpAll(() {
    registerFallbackValue(localAlbum);
    registerFallbackValue(owner);
    registerFallbackValue(remoteAlbum);
    registerFallbackValue(const AlbumAssetCandidates(remoteAssetIds: [], localAssetsToUpload: []));
    registerFallbackValue(const UploadCallbacks());
    registerFallbackValue(<String, String>{});
    registerFallbackValue(<String>[]);
    registerFallbackValue(<LocalAsset>[]);
    registerFallbackValue(Completer<void>());
  });

  setUp(() {
    mocks.resetAll();
    syncLinkedAlbumService = MockSyncLinkedAlbumService();
    remoteAlbumService = MockRemoteAlbumService();
    sut = FolderAlbumService(
      mocks.localAlbum.repo,
      mocks.localAsset.repo,
      syncLinkedAlbumService,
      remoteAlbumService,
      mocks.nativeApi.api,
    );

    when(() => mocks.localAlbum.repo.getById(localAlbum.id)).thenAnswer((_) async => localAlbum);
    when(() => mocks.localAlbum.repo.getAssetsToHash(localAlbum.id)).thenAnswer((_) async => []);
    when(
      () => syncLinkedAlbumService.ensureLinkedRemoteAlbum(
        localAlbum,
        owner,
        albumName: any(named: 'albumName'),
        targetAlbumId: any(named: 'targetAlbumId'),
      ),
    ).thenAnswer((_) async => remoteAlbum);
    when(() => remoteAlbumService.get(remoteAlbum.id)).thenAnswer((_) async => remoteAlbum);
  });

  test('creates or reuses a linked remote album and adds already uploaded assets', () async {
    final uploaded = LocalAssetFactory.create(id: 'local-asset-1', remoteId: 'remote-asset-1');
    when(
      () => mocks.localAlbum.repo.getAssetsWithRemoteIds(localAlbum.id, owner.id),
    ).thenAnswer((_) async => [uploaded]);
    when(
      () => remoteAlbumService.addAssetsToAlbum(
        albumId: remoteAlbum.id,
        uploader: owner,
        candidates: any(named: 'candidates'),
        uploadCallbacks: any(named: 'uploadCallbacks'),
        cancelToken: any(named: 'cancelToken'),
      ),
    ).thenAnswer((invocation) async {
      final candidates = invocation.namedArguments[#candidates] as AlbumAssetCandidates;
      expect(candidates.remoteAssetIds, ['remote-asset-1']);
      expect(candidates.localAssetsToUpload, isEmpty);
      return 1;
    });

    final result = await sut.createFromLocalFolder(localAlbum: localAlbum, owner: owner, albumName: 'Vacances');

    expect(result.album.id, remoteAlbum.id);
    expect(result.addedCount, 1);
    expect(result.localAssetCount, 1);
    verify(
      () =>
          syncLinkedAlbumService.ensureLinkedRemoteAlbum(localAlbum, owner, albumName: 'Vacances', targetAlbumId: null),
    ).called(1);
    verifyNever(() => mocks.nativeApi.api.hashAssets(any(), allowNetworkAccess: any(named: 'allowNetworkAccess')));
  });

  test('uses the folder name by default when no target is chosen', () async {
    when(() => mocks.localAlbum.repo.getAssetsWithRemoteIds(localAlbum.id, owner.id)).thenAnswer((_) async => []);

    final result = await sut.createFromLocalFolder(localAlbum: localAlbum, owner: owner);

    expect(result.album.id, remoteAlbum.id);
    verify(
      () =>
          syncLinkedAlbumService.ensureLinkedRemoteAlbum(localAlbum, owner, albumName: 'Vacances', targetAlbumId: null),
    ).called(1);
  });

  test('retarget moves folder photos and does not remove unrelated album assets', () async {
    final linkedAlbum = LocalAlbumFactory.create(id: 'local-1', name: 'Christmas', linkedRemoteAlbumId: 'remote-old');
    final nextAlbum = RemoteAlbumFactory.create(id: 'remote-new', name: 'Happy Christmas!', ownerId: owner.id);
    final folderPhoto = LocalAssetFactory.create(id: 'local-asset-folder', remoteId: 'remote-asset-folder');
    when(() => mocks.localAlbum.repo.getById(linkedAlbum.id)).thenAnswer((_) async => linkedAlbum);
    when(() => mocks.localAlbum.repo.getAssetsToHash(linkedAlbum.id)).thenAnswer((_) async => []);
    when(
      () => syncLinkedAlbumService.ensureLinkedRemoteAlbum(
        linkedAlbum,
        owner,
        albumName: any(named: 'albumName'),
        targetAlbumId: any(named: 'targetAlbumId'),
      ),
    ).thenAnswer((_) async => nextAlbum);
    when(
      () => mocks.localAlbum.repo.getAssetsWithRemoteIds(linkedAlbum.id, owner.id),
    ).thenAnswer((_) async => [folderPhoto]);
    when(
      () => remoteAlbumService.addAssets(albumId: nextAlbum.id, assetIds: ['remote-asset-folder']),
    ).thenAnswer((_) async => (added: 1, failed: 0));
    when(
      () => remoteAlbumService.removeAssets(albumId: 'remote-old', assetIds: ['remote-asset-folder']),
    ).thenAnswer((_) async => 1);
    when(
      () => remoteAlbumService.addAssetsToAlbum(
        albumId: nextAlbum.id,
        uploader: owner,
        candidates: any(named: 'candidates'),
        uploadCallbacks: any(named: 'uploadCallbacks'),
        cancelToken: any(named: 'cancelToken'),
      ),
    ).thenAnswer((_) async => 1);
    when(() => remoteAlbumService.get(nextAlbum.id)).thenAnswer((_) async => nextAlbum);

    final result = await sut.createFromLocalFolder(
      localAlbum: linkedAlbum,
      owner: owner,
      albumName: nextAlbum.name,
      targetAlbumId: nextAlbum.id,
    );

    expect(result.album.id, nextAlbum.id);
    verify(() => remoteAlbumService.addAssets(albumId: nextAlbum.id, assetIds: ['remote-asset-folder'])).called(1);
    verify(() => remoteAlbumService.removeAssets(albumId: 'remote-old', assetIds: ['remote-asset-folder'])).called(1);
    verifyNever(() => remoteAlbumService.removeAssets(albumId: 'remote-old', assetIds: ['unrelated-asset']));
  });

  test('uploads local-only photos after hashing the selected folder', () async {
    final localOnly = LocalAssetFactory.create(id: 'local-asset-2');
    when(() => mocks.localAlbum.repo.getAssetsToHash(localAlbum.id)).thenAnswer((_) async => [localOnly]);
    when(
      () => mocks.nativeApi.api.hashAssets(any(), allowNetworkAccess: true),
    ).thenAnswer((_) async => [HashResult(assetId: 'local-asset-2', hash: 'abc')]);
    when(() => mocks.localAsset.repo.updateHashes(any())).thenAnswer((_) async {});
    when(
      () => mocks.localAlbum.repo.getAssetsWithRemoteIds(localAlbum.id, owner.id),
    ).thenAnswer((_) async => [localOnly]);
    when(
      () => remoteAlbumService.addAssetsToAlbum(
        albumId: remoteAlbum.id,
        uploader: owner,
        candidates: any(named: 'candidates'),
        uploadCallbacks: any(named: 'uploadCallbacks'),
        cancelToken: any(named: 'cancelToken'),
      ),
    ).thenAnswer((invocation) async {
      final candidates = invocation.namedArguments[#candidates] as AlbumAssetCandidates;
      expect(candidates.remoteAssetIds, isEmpty);
      expect(candidates.localAssetsToUpload.map((asset) => asset.id), ['local-asset-2']);
      return 1;
    });

    final result = await sut.createFromLocalFolder(localAlbum: localAlbum, owner: owner);

    expect(result.addedCount, 1);
    verify(() => mocks.nativeApi.api.hashAssets(['local-asset-2'], allowNetworkAccess: true)).called(1);
    verify(() => mocks.localAsset.repo.updateHashes({'local-asset-2': 'abc'})).called(1);
  });

  test('throws when the job is cancelled after hashing', () async {
    final token = Completer<void>()..complete();

    await expectLater(
      sut.createFromLocalFolder(localAlbum: localAlbum, owner: owner, cancelToken: token),
      throwsA(isA<FolderAlbumCancelled>()),
    );
    verifyNever(
      () => syncLinkedAlbumService.ensureLinkedRemoteAlbum(
        any(),
        any(),
        albumName: any(named: 'albumName'),
        targetAlbumId: any(named: 'targetAlbumId'),
      ),
    );
  });

  test('throws when the job is cancelled during upload', () async {
    final token = Completer<void>();
    final localOnly = LocalAssetFactory.create(id: 'local-asset-3');
    when(
      () => mocks.localAlbum.repo.getAssetsWithRemoteIds(localAlbum.id, owner.id),
    ).thenAnswer((_) async => [localOnly]);
    when(
      () => remoteAlbumService.addAssetsToAlbum(
        albumId: remoteAlbum.id,
        uploader: owner,
        candidates: any(named: 'candidates'),
        uploadCallbacks: any(named: 'uploadCallbacks'),
        cancelToken: any(named: 'cancelToken'),
      ),
    ).thenAnswer((_) async {
      token.complete();
      return 0;
    });

    await expectLater(
      sut.createFromLocalFolder(localAlbum: localAlbum, owner: owner, cancelToken: token),
      throwsA(isA<FolderAlbumCancelled>()),
    );
    verifyNever(() => remoteAlbumService.get(remoteAlbum.id));
  });
}
