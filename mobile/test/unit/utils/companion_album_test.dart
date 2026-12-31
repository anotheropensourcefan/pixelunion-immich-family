import 'package:flutter_test/flutter_test.dart';
import 'package:immich_mobile/domain/utils/album_favorites_naming.dart';
import 'package:immich_mobile/domain/utils/companion_album.dart';

import '../factories/remote_album_factory.dart';

void main() {
  const naming = AlbumFavoritesNaming();
  final parent = RemoteAlbumFactory.create(id: 'vacances', name: 'Vacances', ownerId: 'owner');
  final companion = RemoteAlbumFactory.create(id: 'vacances-fav', name: 'Vacances 🤍', ownerId: 'owner');
  final other = RemoteAlbumFactory.create(id: 'family', name: 'Family', ownerId: 'owner');

  group('CompanionAlbumIndex', () {
    test('pairs albums from the stored naming rule', () {
      final index = CompanionAlbumIndex.build(albums: [parent, companion, other], naming: naming);

      expect(index.companionIdOf(parent.id), companion.id);
      expect(index.parentIdOf(companion.id), parent.id);
      expect(index.displayName(parent), 'Vacances');
      expect(index.displayName(companion), 'Vacances');
    });

    test('hides a companion only when its parent is in the same filtered list', () {
      final index = CompanionAlbumIndex.build(albums: [parent, companion, other], naming: naming);

      expect(index.hideCompanions([parent, companion, other]).map((album) => album.id), [parent.id, other.id]);
      expect(index.hideCompanions([companion, other]).map((album) => album.id), [companion.id, other.id]);
    });

    test('keeps companion hiding compatible with a later extra album-list filter', () {
      final index = CompanionAlbumIndex.build(albums: [parent, companion, other], naming: naming);
      final autoFiltered = [parent, other];

      expect(index.hideCompanions(autoFiltered).map((album) => album.id), [parent.id, other.id]);
    });

    test('finds the parent when the query matches the companion name', () {
      final index = CompanionAlbumIndex.build(albums: [parent, companion, other], naming: naming);
      final expanded = index.expandSearchMatches(
        albums: [parent, companion, other],
        filtered: [companion],
        query: '🤍',
      );

      expect(expanded.map((album) => album.id), containsAll([parent.id, companion.id]));
      expect(index.hideCompanions(expanded).map((album) => album.id), [parent.id]);
    });
  });
}
