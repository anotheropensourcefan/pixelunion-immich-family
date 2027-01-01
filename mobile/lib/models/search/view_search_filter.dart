import 'package:immich_mobile/domain/models/album/album.model.dart';
import 'package:immich_mobile/domain/models/person.model.dart';
import 'package:immich_mobile/models/search/search_filter.model.dart';

SearchFilter albumViewSearchFilter(RemoteAlbum album) {
  return SearchFilter.empty().copyWith(albums: {SearchAlbumSelection(album: album)});
}

SearchFilter personViewSearchFilter(Person person) {
  return SearchFilter.empty().copyWith(people: {SearchPersonSelection(person: person)});
}

SearchFilter placeViewSearchFilter(String place) {
  return SearchFilter.empty().copyWith(location: SearchLocationFilter(city: place));
}

SearchFilter favoriteViewSearchFilter() {
  return SearchFilter.empty().copyWith(rating: const SearchRatingFilter(favorite: SearchDisplayMode.include)).syncedDisplay();
}

bool viewFilterHasExtras(SearchFilter filter, SearchFilter preset) {
  return filter.syncedDisplay() != preset.syncedDisplay();
}
