import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:immich_mobile/domain/models/people_sort.dart';
import 'package:immich_mobile/domain/models/place_sort.dart';
import 'package:immich_mobile/providers/infrastructure/settings.provider.dart';

final peopleSortProvider = Provider<PeopleSort>((ref) {
  final library = ref.watch(appConfigProvider.select((config) => config.library));
  return PeopleSort(mode: library.peopleSortMode, isReverse: library.peopleIsReverse);
});

final placeSortProvider = Provider<PlaceSort>((ref) {
  final library = ref.watch(appConfigProvider.select((config) => config.library));
  return PlaceSort(mode: library.placeSortMode, isReverse: library.placeIsReverse);
});

final placesLocationAllTimeProvider = Provider<bool>((ref) {
  return ref.watch(appConfigProvider.select((config) => config.library.placesLocationAllTime));
});

final placesLocationSessionOnceProvider = StateProvider<bool>((ref) => false);

final placesCurrentLocationProvider = StateProvider<GeoPoint?>((ref) => null);
