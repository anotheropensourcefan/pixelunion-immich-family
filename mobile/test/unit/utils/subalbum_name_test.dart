import 'package:flutter_test/flutter_test.dart';
import 'package:immich_mobile/domain/services/remote_album.service.dart';
import 'package:immich_mobile/domain/utils/subalbum_name.dart';
import 'package:immich_mobile/models/albums/album_search.model.dart';

import '../../service.mocks.dart';
import '../factories/remote_album_factory.dart';
import '../mocks.dart';

void main() {
  final parent = RemoteAlbumFactory.create(id: 'vacances', name: 'Vacances');
  final child = RemoteAlbumFactory.create(id: 'plage', name: 'Vacances > Plage');
  final grandchild = RemoteAlbumFactory.create(id: 'couchers', name: 'Vacances > Plage > Couchers');
  final otherChild = RemoteAlbumFactory.create(id: 'montagne', name: 'Vacances > Montagne');
  final orphan = RemoteAlbumFactory.create(id: 'orphan', name: 'Missing > Plage');
  final unrelated = RemoteAlbumFactory.create(id: 'family', name: 'Family');
  final albums = [parent, child, grandchild, otherChild, orphan, unrelated];

  group('SubalbumName', () {
    test('parses parent path from the last separator', () {
      expect(SubalbumName.parentPath('Vacances'), isNull);
      expect(SubalbumName.parentPath('Vacances > Plage'), 'Vacances');
      expect(SubalbumName.parentPath('Vacances > Plage > Couchers'), 'Vacances > Plage');
      expect(SubalbumName.leafName('Vacances > Plage > Couchers'), 'Couchers');
    });

    test('joins parent and leaf with the server separator', () {
      expect(SubalbumName.join('Vacances', 'Plage'), 'Vacances > Plage');
      expect(SubalbumName.isValidLeaf('Plage'), isTrue);
      expect(SubalbumName.isValidLeaf(''), isFalse);
      expect(SubalbumName.isValidLeaf('Plage > Couchers'), isFalse);
    });

    test('hides nested children that have a visible parent', () {
      expect(SubalbumName.topLevelAlbums(albums).map((album) => album.name), ['Vacances', 'Missing > Plage', 'Family']);
    });

    test('keeps an orphan on the top-level list with its full name', () {
      expect(SubalbumName.topLevelAlbums([orphan, unrelated]).map((album) => album.name), [
        'Missing > Plage',
        'Family',
      ]);
      expect(SubalbumName.displayName(orphan, [orphan, unrelated]), 'Missing > Plage');
    });

    test('returns only direct children, not deeper descendants', () {
      expect(SubalbumName.directChildren(parent, albums).map((album) => album.name), [
        'Vacances > Plage',
        'Vacances > Montagne',
      ]);
      expect(SubalbumName.directChildren(child, albums).map((album) => album.name), ['Vacances > Plage > Couchers']);
    });

    test('shows the leaf name only when the parent album exists', () {
      expect(SubalbumName.displayName(child, albums), 'Plage');
      expect(SubalbumName.displayName(grandchild, albums), 'Couchers');
      expect(SubalbumName.displayName(parent, albums), 'Vacances');
    });

    test('rewrites descendant prefixes when a parent is renamed', () {
      expect(
        SubalbumName.rewrittenDescendantName(
          descendantName: 'Vacances > Plage',
          oldParent: 'Vacances',
          newParent: 'Été',
        ),
        'Été > Plage',
      );
      expect(
        SubalbumName.rewrittenDescendantName(
          descendantName: 'Vacances > Plage > Couchers',
          oldParent: 'Vacances',
          newParent: 'Été',
        ),
        'Été > Plage > Couchers',
      );
      expect(SubalbumName.descendants('Vacances', albums).map((album) => album.name), [
        'Vacances > Plage',
        'Vacances > Plage > Couchers',
        'Vacances > Montagne',
      ]);
    });
  });

  test('search still matches nested albums by the full server name', () {
    final service = RemoteAlbumService(
      RepositoryMocks().remoteAlbum,
      RepositoryMocks().albumApi,
      MockForegroundUploadService(),
    );

    final result = service.searchAlbums(albums, 'Plage', parent.ownerId, QuickFilterMode.all);

    expect(result.map((album) => album.name), ['Vacances > Plage', 'Vacances > Plage > Couchers', 'Missing > Plage']);
  });
}
