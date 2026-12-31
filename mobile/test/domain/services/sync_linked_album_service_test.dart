import 'package:flutter_test/flutter_test.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:immich_mobile/domain/services/sync_linked_album.service.dart';
import 'package:immich_mobile/providers/infrastructure/db.provider.dart';
import 'package:immich_mobile/providers/infrastructure/store.provider.dart';
import 'package:immich_mobile/repositories/album_api_repository.dart';
import 'package:mocktail/mocktail.dart';

import '../../infrastructure/repository.mock.dart';
import '../../service.mocks.dart';
import '../../unit/factories/local_album_factory.dart';
import '../../unit/factories/remote_album_factory.dart';
import '../../unit/factories/user_factory.dart';

void main() {
  // A container with the service's deps overridden but cancellationProvider left
  // alone, i.e. the root (main) isolate, where cancellationProvider has no
  // override and throws if read. The UI reads this provider here.
  ProviderContainer rootContainer() {
    final drift = MockDrift();
    when(() => drift.localAlbumRepository).thenReturn(MockLocalAlbumRepository());
    when(() => drift.remoteAlbumRepository).thenReturn(MockRemoteAlbumRepository());
    final container = ProviderContainer(
      overrides: [
        driftProvider.overrideWithValue(drift),
        albumApiRepositoryProvider.overrideWithValue(MockAlbumApiRepository()),
        storeServiceProvider.overrideWithValue(MockStoreService()),
      ],
    );
    addTearDown(container.dispose);
    return container;
  }

  // Regression for #29125 (Sync Albums toggle) and #29119 (can't leave the album
  // selection screen): #28694 made the provider watch cancellationProvider, so
  // reading it off the isolate threw. The cancellation now lives on the isolate
  // call path, not the provider, so the UI can build it.
  test('builds on the root isolate without a cancellationProvider override', () {
    final container = rootContainer();

    expect(() => container.read(syncLinkedAlbumServiceProvider), returnsNormally);
    expect(container.read(syncLinkedAlbumServiceProvider), isA<SyncLinkedAlbumService>());
  });

  test('manageLinkedAlbums runs from the UI without a cancellation signal', () {
    final service = rootContainer().read(syncLinkedAlbumServiceProvider);

    expect(service.manageLinkedAlbums(const [], 'user-1'), completes);
  });

  group('ensureLinkedRemoteAlbum', () {
    late MockLocalAlbumRepository localAlbumRepository;
    late MockRemoteAlbumRepository remoteAlbumRepository;
    late MockAlbumApiRepository albumApiRepository;
    late SyncLinkedAlbumService service;

    final owner = UserFactory.createDto(id: 'user-1');

    setUpAll(() {
      registerFallbackValue(UserFactory.createDto());
      registerFallbackValue(RemoteAlbumFactory.create());
      registerFallbackValue(<String>[]);
    });

    setUp(() {
      localAlbumRepository = MockLocalAlbumRepository();
      remoteAlbumRepository = MockRemoteAlbumRepository();
      albumApiRepository = MockAlbumApiRepository();
      service = SyncLinkedAlbumService(
        localAlbumRepository,
        remoteAlbumRepository,
        albumApiRepository,
        MockStoreService(),
      );
    });

    test('reuses an existing linked remote album', () async {
      final remoteAlbum = RemoteAlbumFactory.create(id: 'remote-1', name: 'Vacances', ownerId: owner.id);
      final localAlbum = LocalAlbumFactory.create(id: 'local-1', name: 'Camera', linkedRemoteAlbumId: remoteAlbum.id);
      when(() => remoteAlbumRepository.get(remoteAlbum.id)).thenAnswer((_) async => remoteAlbum);

      final result = await service.ensureLinkedRemoteAlbum(localAlbum, owner);

      expect(result.id, remoteAlbum.id);
      verifyNever(() => albumApiRepository.createDriftAlbum(any(), any(), assetIds: any(named: 'assetIds')));
      verifyNever(() => localAlbumRepository.linkRemoteAlbum(any(), any()));
    });

    test('reuses an owned remote album with the same name and links it', () async {
      final remoteAlbum = RemoteAlbumFactory.create(id: 'remote-2', name: 'Vacances', ownerId: owner.id);
      final localAlbum = LocalAlbumFactory.create(id: 'local-2', name: 'Vacances');
      when(() => remoteAlbumRepository.getByName('Vacances', owner.id)).thenAnswer((_) async => remoteAlbum);
      when(() => localAlbumRepository.linkRemoteAlbum(localAlbum.id, remoteAlbum.id)).thenAnswer((_) async {});

      final result = await service.ensureLinkedRemoteAlbum(localAlbum, owner);

      expect(result.id, remoteAlbum.id);
      verify(() => localAlbumRepository.linkRemoteAlbum(localAlbum.id, remoteAlbum.id)).called(1);
      verifyNever(() => albumApiRepository.createDriftAlbum(any(), any(), assetIds: any(named: 'assetIds')));
    });

    test('creates a remote album when none exists and does not require backup album sync', () async {
      final localAlbum = LocalAlbumFactory.create(id: 'local-3', name: 'Vacances');
      final created = RemoteAlbumFactory.create(id: 'remote-3', name: 'Vacances', ownerId: owner.id);
      when(() => remoteAlbumRepository.getByName('Vacances', owner.id)).thenAnswer((_) async => null);
      when(
        () => albumApiRepository.createDriftAlbum('Vacances', owner, assetIds: any(named: 'assetIds')),
      ).thenAnswer((_) async => created);
      when(() => remoteAlbumRepository.create(created, [])).thenAnswer((_) async {});
      when(() => localAlbumRepository.linkRemoteAlbum(localAlbum.id, created.id)).thenAnswer((_) async {});

      final result = await service.ensureLinkedRemoteAlbum(localAlbum, owner);

      expect(result.id, created.id);
      verify(() => albumApiRepository.createDriftAlbum('Vacances', owner, assetIds: any(named: 'assetIds'))).called(1);
      verify(() => localAlbumRepository.linkRemoteAlbum(localAlbum.id, created.id)).called(1);
    });

    test('links by explicit target album id when names differ', () async {
      final targetAlbum = RemoteAlbumFactory.create(id: 'remote-happy', name: 'Happy Christmas!', ownerId: owner.id);
      final localAlbum = LocalAlbumFactory.create(id: 'local-xmas', name: 'Christmas');
      when(() => remoteAlbumRepository.get(targetAlbum.id)).thenAnswer((_) async => targetAlbum);
      when(() => localAlbumRepository.linkRemoteAlbum(localAlbum.id, targetAlbum.id)).thenAnswer((_) async {});

      final result = await service.ensureLinkedRemoteAlbum(localAlbum, owner, targetAlbumId: targetAlbum.id);

      expect(result.id, targetAlbum.id);
      expect(result.name, 'Happy Christmas!');
      verify(() => localAlbumRepository.linkRemoteAlbum(localAlbum.id, targetAlbum.id)).called(1);
      verifyNever(() => remoteAlbumRepository.getByName(any(), any()));
      verifyNever(() => albumApiRepository.createDriftAlbum(any(), any(), assetIds: any(named: 'assetIds')));
    });

    test('replaces an existing link when a different target album id is given', () async {
      final previous = RemoteAlbumFactory.create(id: 'remote-old', name: 'Christmas', ownerId: owner.id);
      final targetAlbum = RemoteAlbumFactory.create(id: 'remote-new', name: 'Happy Christmas!', ownerId: owner.id);
      final localAlbum = LocalAlbumFactory.create(
        id: 'local-xmas',
        name: 'Christmas',
        linkedRemoteAlbumId: previous.id,
      );
      when(() => remoteAlbumRepository.get(targetAlbum.id)).thenAnswer((_) async => targetAlbum);
      when(() => localAlbumRepository.linkRemoteAlbum(localAlbum.id, targetAlbum.id)).thenAnswer((_) async {});

      final result = await service.ensureLinkedRemoteAlbum(localAlbum, owner, targetAlbumId: targetAlbum.id);

      expect(result.id, targetAlbum.id);
      verify(() => localAlbumRepository.linkRemoteAlbum(localAlbum.id, targetAlbum.id)).called(1);
      verifyNever(() => remoteAlbumRepository.get(previous.id));
    });
  });
}
