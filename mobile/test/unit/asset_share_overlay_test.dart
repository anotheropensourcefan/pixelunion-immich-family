import 'package:flutter_test/flutter_test.dart';
import 'package:immich_mobile/domain/models/album/album.model.dart';
import 'package:immich_mobile/domain/models/asset_share_overlay.dart';

import 'factories/remote_album_factory.dart';
import 'factories/user_factory.dart';

void main() {
  final owner = UserFactory.createDto(id: 'owner', name: 'Owner');
  final editor = UserFactory.createDto(id: 'editor', name: 'Editor');
  final viewer = UserFactory.createDto(id: 'viewer', name: 'Viewer');

  test('returns empty overlay when the asset is in no albums', () {
    final overlay = buildAssetShareOverlay(albums: const [], membersByAlbumId: const {});

    expect(overlay.isEmpty, isTrue);
  });

  test('ignores unshared albums', () {
    final album = RemoteAlbumFactory.create(id: 'private', name: 'Private');
    final overlay = buildAssetShareOverlay(
      albums: [album],
      membersByAlbumId: {
        album.id: [AlbumMember(user: owner, role: AlbumUserRole.owner)],
      },
    );

    expect(overlay.isEmpty, isTrue);
  });

  test('collects unique people and shared album names', () {
    final family = RemoteAlbumFactory.create(id: 'family', name: 'Family');
    final trip = RemoteAlbumFactory.create(id: 'trip', name: 'Trip');
    final overlay = buildAssetShareOverlay(
      albums: [trip, family],
      membersByAlbumId: {
        family.id: [
          AlbumMember(user: owner, role: AlbumUserRole.owner),
          AlbumMember(user: editor, role: AlbumUserRole.editor),
        ],
        trip.id: [
          AlbumMember(user: owner, role: AlbumUserRole.owner),
          AlbumMember(user: viewer, role: AlbumUserRole.viewer),
        ],
      },
    );

    expect(overlay.albumNames, ['Family', 'Trip']);
    expect(overlay.people.map((user) => user.id), ['owner', 'editor', 'viewer']);
  });
}
