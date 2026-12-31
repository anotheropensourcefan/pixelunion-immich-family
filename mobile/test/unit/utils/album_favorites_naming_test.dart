import 'package:flutter_test/flutter_test.dart';
import 'package:immich_mobile/domain/utils/album_favorites_naming.dart';

void main() {
  group('AlbumFavoritesNaming', () {
    test('defaults to a clean original name and a marked favorites album', () {
      const naming = AlbumFavoritesNaming();

      expect(naming.parentServerName('Vacances'), 'Vacances');
      expect(naming.companionServerName('Vacances'), 'Vacances 🤍');
      expect(naming.companionNameFromParent('Vacances'), 'Vacances 🤍');
    });

    test('can mark the original album as a prefix', () {
      const naming = AlbumFavoritesNaming(
        markTarget: AlbumFavoritesMarkTarget.original,
        position: AlbumFavoritesMarkerPosition.prefix,
        marker: 'Fav ',
      );

      expect(naming.parentServerName('Vacances'), 'Fav Vacances');
      expect(naming.companionServerName('Vacances'), 'Vacances');
      expect(naming.companionNameFromParent('Fav Vacances'), 'Vacances');
      expect(naming.familyName('Fav Vacances', isCompanion: false), 'Vacances');
      expect(naming.parentServerNameFromTyped('Fav Vacances'), 'Fav Vacances');
    });
  });
}
