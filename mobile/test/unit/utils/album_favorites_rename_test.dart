import 'package:flutter_test/flutter_test.dart';
import 'package:immich_mobile/domain/utils/album_favorites_naming.dart';
import 'package:immich_mobile/domain/utils/album_favorites_rename.dart';

void main() {
  const oldNaming = AlbumFavoritesNaming();
  const newNaming = AlbumFavoritesNaming(
    markTarget: AlbumFavoritesMarkTarget.original,
    position: AlbumFavoritesMarkerPosition.prefix,
    marker: '📀 ',
  );

  test('adds the new original prefix and drops the old favorites suffix', () {
    expect(
      AlbumFavoritesRename.renamedName(
        currentName: 'Vacances',
        isCompanion: false,
        oldNaming: oldNaming,
        newNaming: newNaming,
      ),
      '📀 Vacances',
    );
    expect(
      AlbumFavoritesRename.renamedName(
        currentName: 'Vacances 🤍',
        isCompanion: true,
        oldNaming: oldNaming,
        newNaming: newNaming,
      ),
      'Vacances',
    );
  });

  test('strips an unpaired favorites suffix even when pairing is missing', () {
    expect(
      AlbumFavoritesRename.renamedName(
        currentName: 'Orphan 🤍',
        isCompanion: true,
        oldNaming: oldNaming,
        newNaming: newNaming,
      ),
      'Orphan',
    );
  });
}
