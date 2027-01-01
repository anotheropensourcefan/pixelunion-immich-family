import 'dart:math' as math;

import 'package:immich_mobile/constants/enums.dart';
import 'package:immich_mobile/generated/translations.g.dart';

enum PlaceSortMode {
  closest,
  newestPhoto,
  itemCount;

  SortOrder get defaultOrder => switch (this) {
    PlaceSortMode.closest => SortOrder.asc,
    PlaceSortMode.newestPhoto => SortOrder.desc,
    PlaceSortMode.itemCount => SortOrder.desc,
  };

  String label(Translations t) => switch (this) {
    PlaceSortMode.closest => t.places_sort_closest,
    PlaceSortMode.newestPhoto => t.local_album_sort_newest,
    PlaceSortMode.itemCount => t.local_album_sort_count,
  };

  SortOrder effectiveOrder(bool isReverse) => isReverse ? defaultOrder.reverse() : defaultOrder;
}

class PlaceSummary {
  final String city;
  final String thumbnailAssetId;
  final int assetCount;
  final DateTime? newestPhotoAt;
  final double? latitude;
  final double? longitude;

  const PlaceSummary({
    required this.city,
    required this.thumbnailAssetId,
    required this.assetCount,
    this.newestPhotoAt,
    this.latitude,
    this.longitude,
  });

  bool get hasCoordinates => latitude != null && longitude != null;
}

class GeoPoint {
  final double latitude;
  final double longitude;

  const GeoPoint({required this.latitude, required this.longitude});
}

class PlaceSort {
  final PlaceSortMode mode;
  final bool isReverse;

  const PlaceSort({this.mode = PlaceSortMode.newestPhoto, this.isReverse = false});

  List<PlaceSummary> apply(List<PlaceSummary> places, {GeoPoint? currentLocation}) {
    final sorted = [...places]..sort((a, b) => _compare(a, b, currentLocation));
    if (isReverse) {
      return sorted.reversed.toList();
    }
    return sorted;
  }

  int _compare(PlaceSummary a, PlaceSummary b, GeoPoint? currentLocation) {
    final primary = switch (mode) {
      PlaceSortMode.closest => _compareDistance(a, b, currentLocation),
      PlaceSortMode.newestPhoto => _compareDateDesc(a.newestPhotoAt, b.newestPhotoAt),
      PlaceSortMode.itemCount => b.assetCount.compareTo(a.assetCount),
    };
    if (primary != 0) {
      return primary;
    }
    return a.city.toLowerCase().compareTo(b.city.toLowerCase());
  }
}

double? distanceKm(PlaceSummary place, GeoPoint? currentLocation) {
  if (currentLocation == null || !place.hasCoordinates) {
    return null;
  }
  return haversineKm(currentLocation.latitude, currentLocation.longitude, place.latitude!, place.longitude!);
}

double haversineKm(double lat1, double lon1, double lat2, double lon2) {
  const earthKm = 6371.0;
  final dLat = _radians(lat2 - lat1);
  final dLon = _radians(lon2 - lon1);
  final a =
      math.sin(dLat / 2) * math.sin(dLat / 2) +
      math.cos(_radians(lat1)) * math.cos(_radians(lat2)) * math.sin(dLon / 2) * math.sin(dLon / 2);
  return 2 * earthKm * math.atan2(math.sqrt(a), math.sqrt(1 - a));
}

String formatDistanceKm(double km) {
  if (km < 10) {
    return km.toStringAsFixed(1);
  }
  return km.round().toString();
}

double _radians(double degrees) => degrees * math.pi / 180;

int _compareDistance(PlaceSummary a, PlaceSummary b, GeoPoint? currentLocation) {
  final distanceA = distanceKm(a, currentLocation);
  final distanceB = distanceKm(b, currentLocation);
  if (distanceA == null && distanceB == null) {
    return 0;
  }
  if (distanceA == null) {
    return 1;
  }
  if (distanceB == null) {
    return -1;
  }
  return distanceA.compareTo(distanceB);
}

int _compareDateDesc(DateTime? a, DateTime? b) {
  if (a == null && b == null) {
    return 0;
  }
  if (a == null) {
    return 1;
  }
  if (b == null) {
    return -1;
  }
  return b.compareTo(a);
}
