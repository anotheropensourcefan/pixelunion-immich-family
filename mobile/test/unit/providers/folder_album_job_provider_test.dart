import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:immich_mobile/domain/services/folder_album.service.dart';
import 'package:immich_mobile/providers/backup/asset_upload_progress.provider.dart';
import 'package:immich_mobile/providers/infrastructure/album.provider.dart';
import 'package:immich_mobile/providers/infrastructure/folder_album.provider.dart';
import 'package:immich_mobile/providers/infrastructure/folder_album_job.provider.dart';
import 'package:immich_mobile/providers/infrastructure/toast.provider.dart';
import 'package:immich_mobile/services/foreground_upload.service.dart';
import 'package:mocktail/mocktail.dart';

import '../../service.mocks.dart';
import '../factories/local_album_factory.dart';
import '../factories/remote_album_factory.dart';
import '../factories/user_factory.dart';

class MockFolderAlbumService extends Mock implements FolderAlbumService {}

void main() {
  late MockFolderAlbumService folderAlbumService;
  late MockRemoteAlbumService remoteAlbumService;
  late MockToastService toast;
  late ProviderContainer container;

  final owner = UserFactory.createDto(id: 'user-1');
  final localAlbum = LocalAlbumFactory.create(id: 'local-1', name: 'Vacances');
  final remoteAlbum = RemoteAlbumFactory.create(id: 'remote-1', name: 'Vacances', ownerId: owner.id);

  setUpAll(() {
    registerFallbackValue(localAlbum);
    registerFallbackValue(owner);
    registerFallbackValue(Completer<void>());
    registerFallbackValue(const UploadCallbacks());
    registerFallbackValue((FolderAlbumPhase _) {});
  });

  setUp(() {
    folderAlbumService = MockFolderAlbumService();
    remoteAlbumService = MockRemoteAlbumService();
    toast = MockToastService();
    when(() => remoteAlbumService.getAll()).thenAnswer((_) async => [remoteAlbum]);
    when(() => toast.error(any())).thenReturn(null);

    container = ProviderContainer(
      overrides: [
        folderAlbumServiceProvider.overrideWithValue(folderAlbumService),
        remoteAlbumServiceProvider.overrideWithValue(remoteAlbumService),
        toastServiceProvider.overrideWithValue(toast),
      ],
    );
  });

  tearDown(() {
    container.dispose();
  });

  void stubCreate(Future<FolderAlbumResult> Function(Invocation invocation) answer) {
    when(
      () => folderAlbumService.createFromLocalFolder(
        localAlbum: any(named: 'localAlbum'),
        owner: any(named: 'owner'),
        albumName: any(named: 'albumName'),
        targetAlbumId: any(named: 'targetAlbumId'),
        cancelToken: any(named: 'cancelToken'),
        uploadCallbacks: any(named: 'uploadCallbacks'),
        onPhase: any(named: 'onPhase'),
      ),
    ).thenAnswer(answer);
  }

  test('runs the folder album job without requiring the page to stay mounted', () async {
    stubCreate((invocation) async {
      final onPhase = invocation.namedArguments[#onPhase] as void Function(FolderAlbumPhase)?;
      onPhase?.call(FolderAlbumPhase.uploading);
      final callbacks = invocation.namedArguments[#uploadCallbacks] as UploadCallbacks;
      callbacks.onProgress?.call('asset-1', 'photo.jpg', 50, 100);
      expect(container.read(folderAlbumJobProvider).isRunning, isTrue);
      expect(container.read(folderAlbumJobProvider).phase, FolderAlbumPhase.uploading);
      expect(container.read(assetUploadProgressProvider)['asset-1'], 0.5);
      callbacks.onSuccess?.call('asset-1', 'remote-asset-1');
      return FolderAlbumResult(album: remoteAlbum, addedCount: 1, localAssetCount: 1);
    });

    await container
        .read(folderAlbumJobProvider.notifier)
        .start(localAlbum: localAlbum, owner: owner, albumName: 'Vacances');

    expect(container.read(folderAlbumJobProvider).isRunning, isFalse);
    expect(container.read(folderAlbumJobProvider).completedAlbum?.id, remoteAlbum.id);
    expect(container.read(assetUploadProgressProvider), isEmpty);
    expect(container.read(manualUploadCancelTokenProvider), isNull);
    verify(() => remoteAlbumService.getAll()).called(1);
  });

  test('cancel completes the in-flight job token', () async {
    final started = Completer<void>();
    stubCreate((invocation) async {
      started.complete();
      final token = invocation.namedArguments[#cancelToken] as Completer<void>;
      await token.future;
      throw const FolderAlbumCancelled();
    });

    final job = container
        .read(folderAlbumJobProvider.notifier)
        .start(localAlbum: localAlbum, owner: owner, albumName: 'Vacances');
    await started.future;

    expect(container.read(folderAlbumJobProvider).isRunning, isTrue);
    expect(container.read(manualUploadCancelTokenProvider), isNotNull);

    container.read(folderAlbumJobProvider.notifier).cancel();
    await job;

    expect(container.read(folderAlbumJobProvider).isRunning, isFalse);
    expect(container.read(manualUploadCancelTokenProvider), isNull);
    verify(() => toast.error(any())).called(1);
    expect(container.read(folderAlbumJobProvider).completedAlbum, isNull);
  });

  test('ignores a second start while a job is already running', () async {
    final release = Completer<void>();
    stubCreate((_) async {
      await release.future;
      return FolderAlbumResult(album: remoteAlbum, addedCount: 0, localAssetCount: 0);
    });

    final first = container
        .read(folderAlbumJobProvider.notifier)
        .start(localAlbum: localAlbum, owner: owner, albumName: 'Vacances');
    await Future<void>.delayed(Duration.zero);

    await container
        .read(folderAlbumJobProvider.notifier)
        .start(localAlbum: localAlbum, owner: owner, albumName: 'Other');

    verify(
      () => folderAlbumService.createFromLocalFolder(
        localAlbum: any(named: 'localAlbum'),
        owner: any(named: 'owner'),
        albumName: any(named: 'albumName'),
        targetAlbumId: any(named: 'targetAlbumId'),
        cancelToken: any(named: 'cancelToken'),
        uploadCallbacks: any(named: 'uploadCallbacks'),
        onPhase: any(named: 'onPhase'),
      ),
    ).called(1);

    release.complete();
    await first;
  });

  test('starts the job with an explicit target album id', () async {
    stubCreate((invocation) async {
      expect(invocation.namedArguments[#targetAlbumId], 'remote-happy');
      expect(invocation.namedArguments[#albumName], 'Happy Christmas!');
      return FolderAlbumResult(album: remoteAlbum, addedCount: 0, localAssetCount: 0);
    });

    await container
        .read(folderAlbumJobProvider.notifier)
        .start(localAlbum: localAlbum, owner: owner, albumName: 'Happy Christmas!', targetAlbumId: 'remote-happy');

    verify(
      () => folderAlbumService.createFromLocalFolder(
        localAlbum: localAlbum,
        owner: owner,
        albumName: 'Happy Christmas!',
        targetAlbumId: 'remote-happy',
        cancelToken: any(named: 'cancelToken'),
        uploadCallbacks: any(named: 'uploadCallbacks'),
        onPhase: any(named: 'onPhase'),
      ),
    ).called(1);
  });
}
