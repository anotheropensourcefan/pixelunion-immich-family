import 'package:flutter_test/flutter_test.dart';
import 'package:immich_mobile/domain/models/place_sort.dart';
import 'package:immich_mobile/domain/models/places_location_consent.dart';

void main() {
  const paris = GeoPoint(latitude: 48.8566, longitude: 2.3522);
  const lyon = PlaceSummary(
    city: 'Lyon',
    thumbnailAssetId: 'lyon',
    assetCount: 3,
    latitude: 45.7640,
    longitude: 4.8357,
  );
  const tokyo = PlaceSummary(
    city: 'Tokyo',
    thumbnailAssetId: 'tokyo',
    assetCount: 8,
    newestPhotoAt: null,
    latitude: 35.6762,
    longitude: 139.6503,
  );
  const unknown = PlaceSummary(city: 'Unknown', thumbnailAssetId: 'unknown', assetCount: 1);
  final nantes = PlaceSummary(
    city: 'Nantes',
    thumbnailAssetId: 'nantes',
    assetCount: 5,
    newestPhotoAt: DateTime(2026, 12, 20),
    latitude: 47.2184,
    longitude: -1.5536,
  );
  final lyonDated = PlaceSummary(
    city: lyon.city,
    thumbnailAssetId: lyon.thumbnailAssetId,
    assetCount: lyon.assetCount,
    newestPhotoAt: DateTime(2026, 1, 1),
    latitude: lyon.latitude,
    longitude: lyon.longitude,
  );

  test('sorts closest first and keeps places without coordinates last', () {
    const sort = PlaceSort(mode: PlaceSortMode.closest);

    expect(sort.apply([tokyo, unknown, lyonDated, nantes], currentLocation: paris).map((place) => place.city), [
      'Nantes',
      'Lyon',
      'Tokyo',
      'Unknown',
    ]);
  });

  test('computes kilometres from the current location', () {
    final km = distanceKm(lyon, paris);

    expect(km, isNotNull);
    expect(km!, greaterThan(350));
    expect(km, lessThan(450));
    expect(formatDistanceKm(3.24), '3.2');
    expect(formatDistanceKm(12.6), '13');
  });

  test('sorts newest photo and item count', () {
    expect(
      const PlaceSort(mode: PlaceSortMode.newestPhoto).apply([lyonDated, nantes]).map((place) => place.city),
      ['Nantes', 'Lyon'],
    );
    expect(
      const PlaceSort(mode: PlaceSortMode.itemCount).apply([lyon, tokyo, unknown]).map((place) => place.city),
      ['Tokyo', 'Lyon', 'Unknown'],
    );
  });

  test('closest requires one-time or all-time consent', () {
    expect(PlacesLocationConsent.canSortByClosest(allTime: false, sessionOnce: false), isFalse);
    expect(PlacesLocationConsent.canSortByClosest(allTime: false, sessionOnce: true), isTrue);
    expect(PlacesLocationConsent.canSortByClosest(allTime: true, sessionOnce: false), isTrue);
  });
}
