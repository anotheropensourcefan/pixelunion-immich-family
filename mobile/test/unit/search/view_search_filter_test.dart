import 'package:flutter_test/flutter_test.dart';
import 'package:immich_mobile/domain/models/person.model.dart';
import 'package:immich_mobile/models/search/search_filter.model.dart';
import 'package:immich_mobile/models/search/view_search_filter.dart';

import '../factories/remote_album_factory.dart';

void main() {
  test('album, person, place, and favorites views pre-set their own filter', () {
    final album = RemoteAlbumFactory.create(id: 'album-1', name: 'Vacances');
    const person = Person(id: 'person-1', name: 'Mamie');

    expect(albumViewSearchFilter(album).albums.single.album.id, 'album-1');
    expect(personViewSearchFilter(person).people.single.person.id, 'person-1');
    expect(placeViewSearchFilter('Paris').location.city, 'Paris');
    expect(favoriteViewSearchFilter().favoriteFilter, SearchDisplayMode.include);
  });

  test('detects extra filters on top of the current view preset', () {
    final preset = favoriteViewSearchFilter();
    expect(viewFilterHasExtras(preset, preset), isFalse);
    expect(
      viewFilterHasExtras(
        preset.copyWith(
          people: {
            const SearchPersonSelection(person: Person(id: 'person-1', name: 'Mamie')),
          },
        ),
        preset,
      ),
      isTrue,
    );
  });
}
