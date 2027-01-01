import 'package:flutter_test/flutter_test.dart';
import 'package:immich_mobile/domain/models/album/album.model.dart';
import 'package:immich_mobile/domain/services/remote_album.service.dart';
import 'package:immich_mobile/domain/services/subalbum.service.dart';
import 'package:mocktail/mocktail.dart';

import '../factories/remote_album_factory.dart';
import '../factories/user_factory.dart';

class MockRemoteAlbumService extends Mock implements RemoteAlbumService {}

void main() {
  late MockRemoteAlbumService albumService;
  late SubalbumService sut;
  final owner = UserFactory.createDto(id: 'owner');

  setUpAll(() {
    registerFallbackValue(<String>[]);
    registerFallbackValue(owner);
    registerFallbackValue(AlbumUserRole.editor);
  });

  setUp(() {
    albumService = MockRemoteAlbumService();
    sut = SubalbumService(albumService);
  });

  test('creates missing parent albums without copying sharing or roles', () async {
    final child = RemoteAlbumFactory.create(id: 'plage', name: 'Vacances > Plage', ownerId: owner.id, isShared: true);
    final createdParent = RemoteAlbumFactory.create(id: 'vacances', name: 'Vacances', ownerId: owner.id);

    when(
      () => albumService.createAlbum(title: 'Vacances', owner: owner, assetIds: const []),
    ).thenAnswer((_) async => createdParent);

    final created = await sut.ensureMissingParents(albums: [child], owner: owner);

    expect(created, isTrue);
    verify(() => albumService.createAlbum(title: 'Vacances', owner: owner, assetIds: const [])).called(1);
    verifyNever(
      () => albumService.addUsers(
        albumId: any(named: 'albumId'),
        userIds: any(named: 'userIds'),
      ),
    );
    verifyNever(() => albumService.updateUserRole(any(), userId: any(named: 'userId'), role: any(named: 'role')));
  });

  test('creates intermediate parents before deeper missing parents', () async {
    final leaf = RemoteAlbumFactory.create(id: 'matin', name: 'Vacances > Plage > Matin', ownerId: owner.id);
    final created = <String>[];

    when(() => albumService.createAlbum(title: any(named: 'title'), owner: owner, assetIds: const [])).thenAnswer((
      invocation,
    ) async {
      final title = invocation.namedArguments[#title] as String;
      created.add(title);
      return RemoteAlbumFactory.create(id: title, name: title, ownerId: owner.id);
    });

    final didCreate = await sut.ensureMissingParents(albums: [leaf], owner: owner);

    expect(didCreate, isTrue);
    expect(created, ['Vacances', 'Vacances > Plage']);
    verifyNever(() => albumService.addUsers(albumId: any(named: 'albumId'), userIds: any(named: 'userIds')));
  });

  test('does not create a parent that already exists', () async {
    final parent = RemoteAlbumFactory.create(id: 'vacances', name: 'Vacances', ownerId: owner.id);
    final child = RemoteAlbumFactory.create(id: 'plage', name: 'Vacances > Plage', ownerId: owner.id);

    final created = await sut.ensureMissingParents(albums: [parent, child], owner: owner);

    expect(created, isFalse);
    verifyNever(
      () => albumService.createAlbum(
        title: any(named: 'title'),
        owner: any(named: 'owner'),
        assetIds: any(named: 'assetIds'),
      ),
    );
  });

  test('skips companion albums when looking for missing parents', () async {
    final companion = RemoteAlbumFactory.create(id: 'fav', name: 'Vacances > Plage 🤍', ownerId: owner.id);

    final created = await sut.ensureMissingParents(
      albums: [companion],
      owner: owner,
      skip: (album) => album.id == companion.id,
    );

    expect(created, isFalse);
    verifyNever(
      () => albumService.createAlbum(
        title: any(named: 'title'),
        owner: any(named: 'owner'),
        assetIds: any(named: 'assetIds'),
      ),
    );
  });
}
