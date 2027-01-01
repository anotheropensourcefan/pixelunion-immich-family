import 'package:flutter_test/flutter_test.dart';
import 'package:immich_mobile/domain/models/asset/base_asset.model.dart';
import 'package:immich_mobile/domain/models/person.model.dart';
import 'package:immich_mobile/domain/utils/album_hidden_description.dart';
import 'package:immich_mobile/models/search/search_filter.model.dart';

void main() {
  test('parses the roadmap sync example and hides it from the visible description', () {
    const description = 'Family photos\n--- sync : "Camera", "Mes photos" ---';
    final options = AlbumHiddenDescription.parse(description);

    expect(AlbumHiddenDescription.visible(description), 'Family photos');
    expect(options.syncFolders, ['Camera', 'Mes photos']);
    expect(options.hasSync, isTrue);
    expect(options.hasAuto, isFalse);
  });

  test('parses the roadmap person include and exclude example', () {
    const description = '--- person : include "Papa", exclude "Mama" ---';
    final options = AlbumHiddenDescription.parse(description);

    expect(options.hasAuto, isTrue);
    expect(options.filter!.people.map((selection) => '${selection.mode.name}:${selection.person.name}').toSet(), {
      'include:Papa',
      'exclude:Mama',
    });
    expect(AlbumHiddenDescription.visible(description), isEmpty);
  });

  test('parses the roadmap favorites of album example', () {
    const description = '--- favorites ---\n--- album : "Family" ---';
    final options = AlbumHiddenDescription.parse(description);

    expect(options.filter!.display.favorite, SearchDisplayMode.include);
    expect(options.filter!.albums.single.album.name, 'Family');
    expect(options.filter!.albums.single.mode, SearchMatchMode.include);
  });

  test('writes and reads sync folders and filter rules without dropping the visible description', () {
    final filter = AlbumHiddenDescription.emptySearchFilter().copyWith(
      people: {
        const SearchPersonSelection(
          person: Person(id: 'papa', name: 'Papa'),
          mode: SearchMatchMode.include,
        ),
      },
      display: const SearchDisplayFilters(favorite: SearchDisplayMode.include),
      mediaType: AssetType.other,
    );
    final written = AlbumHiddenDescription.write(
      visible: 'Keep me',
      options: AlbumHiddenOptions(syncFolders: const ['Camera'], filter: filter),
    );
    final parsed = AlbumHiddenDescription.parse(written);

    expect(AlbumHiddenDescription.visible(written), 'Keep me');
    expect(parsed.syncFolders, ['Camera']);
    expect(parsed.filter!.people.single.person.name, 'Papa');
    expect(parsed.filter!.display.favorite, SearchDisplayMode.include);
    expect(written, contains('--- sync : "Camera" ---'));
    expect(written, contains('--- favorites ---'));
  });
}
