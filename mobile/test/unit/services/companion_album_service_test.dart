import 'package:flutter_test/flutter_test.dart';
import 'package:immich_mobile/domain/services/companion_album.service.dart';
import 'package:immich_mobile/domain/utils/album_favorites_naming.dart';
import 'package:immich_mobile/domain/services/remote_album.service.dart';
import 'package:immich_mobile/infrastructure/repositories/remote_album.repository.dart';
import 'package:immich_mobile/infrastructure/repositories/settings.repository.dart';
import 'package:mocktail/mocktail.dart';

import '../../medium/repository_context.dart';
import '../factories/remote_album_factory.dart';
import '../factories/remote_asset_factory.dart';
import '../factories/user_factory.dart';

class MockRemoteAlbumService extends Mock implements RemoteAlbumService {}

class MockRemoteAlbumRepository extends Mock implements RemoteAlbumRepository {}

void main() {
  late MediumRepositoryContext ctx;
  late MockRemoteAlbumService albumService;
  late MockRemoteAlbumRepository repository;
  late CompanionAlbumService sut;
  final owner = UserFactory.createDto(id: 'owner');

  setUpAll(() {
    registerFallbackValue(<String>[]);
    registerFallbackValue(owner);
  });

  setUp(() async {
    ctx = MediumRepositoryContext();
    await SettingsRepository.ensureInitialized(ctx.db);
    albumService = MockRemoteAlbumService();
    repository = MockRemoteAlbumRepository();
    sut = CompanionAlbumService(albumService, repository, SettingsRepository.instance, () => owner);
  });

  tearDown(() async {
    await SettingsRepository.reset();
    await ctx.dispose();
  });

  test('creates a favorites companion with the stored naming rule', () async {
    final parent = RemoteAlbumFactory.create(id: 'vacances', name: 'Vacances', ownerId: owner.id);
    final companion = RemoteAlbumFactory.create(id: 'vacances-fav', name: 'Vacances 🤍', ownerId: owner.id);

    when(() => albumService.getAll()).thenAnswer((_) async => [parent]);
    when(() => repository.getFavoriteAssetIds(parent.id)).thenAnswer((_) async => ['fav-1']);
    when(
      () => albumService.createAlbum(title: 'Vacances 🤍', owner: owner, assetIds: ['fav-1']),
    ).thenAnswer((_) async => companion);

    final created = await sut.ensureCompanion(parent);

    expect(created.id, companion.id);
    expect(SettingsRepository.instance.appConfig.album.companionAlbumIds[parent.id], companion.id);
  });

  test('syncs companion membership to parent favorites', () async {
    when(() => repository.getFavoriteAssetIds('vacances')).thenAnswer((_) async => ['fav-1', 'fav-2']);
    when(
      () => repository.getAssets('vacances-fav'),
    ).thenAnswer((_) async => [RemoteAssetFactory.create(id: 'fav-1'), RemoteAssetFactory.create(id: 'stale')]);
    when(
      () => albumService.addAssets(albumId: 'vacances-fav', assetIds: ['fav-2']),
    ).thenAnswer((_) async => (added: 1, failed: 0));
    when(() => albumService.removeAssets(albumId: 'vacances-fav', assetIds: ['stale'])).thenAnswer((_) async => 1);

    await sut.syncMembership('vacances', 'vacances-fav');

    verify(() => albumService.addAssets(albumId: 'vacances-fav', assetIds: ['fav-2'])).called(1);
    verify(() => albumService.removeAssets(albumId: 'vacances-fav', assetIds: ['stale'])).called(1);
  });

  test('renames the companion when the parent is renamed', () async {
    final parent = RemoteAlbumFactory.create(id: 'vacances', name: 'Ete', ownerId: owner.id);
    final companion = RemoteAlbumFactory.create(id: 'vacances-fav', name: 'Vacances 🤍', ownerId: owner.id);

    when(() => albumService.getAll()).thenAnswer((_) async => [parent, companion]);
    when(
      () => albumService.updateAlbum(companion.id, name: 'Ete 🤍'),
    ).thenAnswer((_) async => companion.copyWith(name: 'Ete 🤍'));

    await SettingsRepository.instance.write(.albumCompanionAlbumIds, {parent.id: companion.id});
    await sut.onParentRenamed(parent);

    verify(() => albumService.updateAlbum(companion.id, name: 'Ete 🤍')).called(1);
  });

  test('renames current albums when the naming convention changes', () async {
    final parent = RemoteAlbumFactory.create(id: 'vacances', name: 'Vacances', ownerId: owner.id);
    final companion = RemoteAlbumFactory.create(id: 'vacances-fav', name: 'Vacances 🤍', ownerId: owner.id);

    await SettingsRepository.instance.write(.albumFavoritesMarkTarget, AlbumFavoritesMarkTarget.original);
    await SettingsRepository.instance.write(.albumFavoritesMarkerPosition, AlbumFavoritesMarkerPosition.prefix);
    await SettingsRepository.instance.write(.albumFavoritesMarkerText, '📀 ');
    await SettingsRepository.instance.write(.albumCompanionAlbumIds, {parent.id: companion.id});

    when(() => albumService.getAll()).thenAnswer((_) async => [parent, companion]);
    when(() => albumService.updateAlbum(parent.id, name: '📀 Vacances')).thenAnswer(
      (_) async => parent.copyWith(name: '📀 Vacances'),
    );
    when(() => albumService.updateAlbum(companion.id, name: 'Vacances')).thenAnswer(
      (_) async => companion.copyWith(name: 'Vacances'),
    );
    when(() => albumService.get(parent.id)).thenAnswer((_) async => parent.copyWith(name: '📀 Vacances'));
    when(() => repository.getFavoriteAssetIds(parent.id)).thenAnswer((_) async => []);
    when(() => repository.getAssets(companion.id)).thenAnswer((_) async => []);

    await sut.applyNamingChange(previous: const AlbumFavoritesNaming(), renameAlbums: true);

    verify(() => albumService.updateAlbum(parent.id, name: '📀 Vacances')).called(greaterThanOrEqualTo(1));
    verify(() => albumService.updateAlbum(companion.id, name: 'Vacances')).called(greaterThanOrEqualTo(1));
  });
}
