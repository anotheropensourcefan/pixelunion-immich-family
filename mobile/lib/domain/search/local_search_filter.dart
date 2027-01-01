import 'package:immich_mobile/domain/models/asset/base_asset.model.dart';
import 'package:immich_mobile/models/search/search_filter.model.dart';

class LocalFilterAsset {
  const LocalFilterAsset({
    required this.id,
    required this.name,
    required this.type,
    required this.createdAt,
    required this.isFavorite,
    required this.visibility,
    this.rating,
    this.city,
    this.state,
    this.country,
    this.make,
    this.model,
    this.description,
    this.personIds = const {},
    this.albumIds = const {},
    this.tagIds = const {},
  });

  final String id;
  final String name;
  final AssetType type;
  final DateTime createdAt;
  final bool isFavorite;
  final AssetVisibility visibility;
  final int? rating;
  final String? city;
  final String? state;
  final String? country;
  final String? make;
  final String? model;
  final String? description;
  final Set<String> personIds;
  final Set<String> albumIds;
  final Set<String> tagIds;
}

bool localAssetMatchesFilter(LocalFilterAsset asset, SearchFilter filter) {
  if (filter.filename != null && filter.filename!.isNotEmpty) {
    final matches = asset.name.toLowerCase().contains(filter.filename!.toLowerCase());
    if (filter.filenameMode == SearchMatchMode.include ? !matches : matches) {
      return false;
    }
  }

  if (filter.description != null && filter.description!.isNotEmpty) {
    final matches = (asset.description ?? '').toLowerCase().contains(filter.description!.toLowerCase());
    if (filter.descriptionMode == SearchMatchMode.include ? !matches : matches) {
      return false;
    }
  }

  if (filter.noPeople) {
    if (asset.personIds.isNotEmpty) {
      return false;
    }
  } else {
    final included = [
      for (final selection in filter.people)
        if (selection.mode == SearchMatchMode.include) selection.person.id,
    ];
    final excluded = {
      for (final selection in filter.people)
        if (selection.mode == SearchMatchMode.exclude) selection.person.id,
    };
    if (filter.onlyThisPerson && included.length == 1) {
      if (asset.personIds.length != 1 || !asset.personIds.contains(included.first)) {
        return false;
      }
    } else {
      if (included.any((id) => !asset.personIds.contains(id))) {
        return false;
      }
      if (excluded.any(asset.personIds.contains)) {
        return false;
      }
    }
  }

  final includedAlbums = [
    for (final selection in filter.albums)
      if (selection.mode == SearchMatchMode.include) selection.album.id,
  ];
  final excludedAlbums = [
    for (final selection in filter.albums)
      if (selection.mode == SearchMatchMode.exclude) selection.album.id,
  ];
  if (includedAlbums.any((id) => !asset.albumIds.contains(id))) {
    return false;
  }
  if (excludedAlbums.any(asset.albumIds.contains)) {
    return false;
  }

  if (filter.resolvedAccessAlbumIds.isNotEmpty &&
      filter.resolvedAccessAlbumIds.every((id) => !asset.albumIds.contains(id))) {
    return false;
  }
  if (filter.resolvedExcludedAccessAlbumIds.any(asset.albumIds.contains)) {
    return false;
  }

  switch (filter.inAlbumFilter) {
    case SearchDisplayMode.include:
      if (asset.albumIds.isEmpty) {
        return false;
      }
    case SearchDisplayMode.exclude:
      if (asset.albumIds.isNotEmpty) {
        return false;
      }
    case SearchDisplayMode.off:
      break;
  }

  if (!_matchesText(asset.city, filter.location.city, filter.location.mode) ||
      !_matchesText(asset.state, filter.location.state, filter.location.mode) ||
      !_matchesText(asset.country, filter.location.country, filter.location.mode)) {
    return false;
  }

  if (!_matchesText(asset.make, filter.camera.make, filter.camera.mode) ||
      !_matchesText(asset.model, filter.camera.model, filter.camera.mode)) {
    return false;
  }

  if (filter.date.isSet) {
    final taken = asset.createdAt;
    final inRange =
        (filter.date.takenAfter == null || !taken.isBefore(filter.date.takenAfter!)) &&
        (filter.date.takenBefore == null || !taken.isAfter(filter.date.takenBefore!));
    if (filter.date.mode == SearchMatchMode.include ? !inRange : inRange) {
      return false;
    }
  }

  switch (filter.archiveFilter) {
    case SearchDisplayMode.include:
      if (asset.visibility != AssetVisibility.archive) {
        return false;
      }
    case SearchDisplayMode.exclude:
      if (asset.visibility == AssetVisibility.archive) {
        return false;
      }
    case SearchDisplayMode.off:
      break;
  }

  if (filter.mediaType != AssetType.other) {
    final matches = asset.type == filter.mediaType;
    if (filter.mediaTypeMode == SearchMatchMode.include ? !matches : matches) {
      return false;
    }
  }

  if (filter.rating.isRatingSet && !_matchesRating(asset.rating, filter.rating)) {
    return false;
  }

  switch (filter.favoriteFilter) {
    case SearchDisplayMode.include:
      if (!asset.isFavorite) {
        return false;
      }
    case SearchDisplayMode.exclude:
      if (asset.isFavorite) {
        return false;
      }
    case SearchDisplayMode.off:
      break;
  }

  for (final selection in filter.tags ?? const <SearchTagSelection>{}) {
    final hasTag = asset.tagIds.contains(selection.tag.id);
    if (selection.mode == SearchMatchMode.include ? !hasTag : hasTag) {
      return false;
    }
  }

  return true;
}

bool _matchesText(String? actual, String? expected, SearchMatchMode mode) {
  if (expected == null) {
    return true;
  }
  final matches = actual == expected;
  return mode == SearchMatchMode.include ? matches : !matches;
}

bool _matchesRating(int? actual, SearchRatingFilter rating) {
  final expected = rating.rating.unwrapOrNull;
  final compares = rating.effectiveCompares;
  if (expected == null) {
    final isUnrated = actual == null;
    if (compares.contains(SearchRatingCompare.equal) && compares.length == 1) {
      return isUnrated;
    }
    return !isUnrated;
  }

  final value = actual ?? -1;
  final less = compares.contains(SearchRatingCompare.less) && value < expected;
  final equal = compares.contains(SearchRatingCompare.equal) && actual == expected;
  final greater = compares.contains(SearchRatingCompare.greater) && actual != null && actual > expected;
  return less || equal || greater;
}
