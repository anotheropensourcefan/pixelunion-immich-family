import 'package:immich_mobile/domain/models/asset/base_asset.model.dart' hide AssetVisibility;
import 'package:immich_mobile/models/search/search_filter.model.dart';
import 'package:openapi/api.dart' as api;

api.IdsFilter? idsFilter({List<String> all = const [], List<String> any = const [], List<String> none = const []}) {
  if (all.isEmpty && any.isEmpty && none.isEmpty) {
    return null;
  }

  return api.IdsFilter(
    all: all.isEmpty ? const api.Optional.absent() : api.Optional.present(all),
    any: any.isEmpty ? const api.Optional.absent() : api.Optional.present(any),
    none: none.isEmpty ? const api.Optional.absent() : api.Optional.present(none),
  );
}

api.StringFilterNullable stringEqualsOrNot(String value, SearchMatchMode mode) {
  return api.StringFilterNullable(
    eq: mode == SearchMatchMode.include ? api.Optional.present(value) : const api.Optional.absent(),
    in_: const api.Optional.absent(),
    ne: mode == SearchMatchMode.exclude ? api.Optional.present(value) : const api.Optional.absent(),
    notIn: const api.Optional.absent(),
  );
}

api.StringPatternFilter? patternContains(String? value, SearchMatchMode mode) {
  if (value == null || value.isEmpty) {
    return null;
  }

  return api.StringPatternFilter(
    in_: const api.Optional.absent(),
    notIn: const api.Optional.absent(),
    like: mode == SearchMatchMode.include ? api.Optional.present(value) : const api.Optional.absent(),
    notLike: mode == SearchMatchMode.exclude ? api.Optional.present(value) : const api.Optional.absent(),
  );
}

api.DateFilter? includedTakenAt(SearchDateFilter date) {
  if (!date.isSet || date.mode == SearchMatchMode.exclude) {
    return null;
  }

  return api.DateFilter(
    gte: date.takenAfter == null ? const api.Optional.absent() : api.Optional.present(date.takenAfter),
    lte: date.takenBefore == null ? const api.Optional.absent() : api.Optional.present(date.takenBefore),
  );
}

List<api.SearchFilterBranch> excludedDateBranches(SearchDateFilter date) {
  if (!date.isSet || date.mode != SearchMatchMode.exclude) {
    return const [];
  }

  return [
    if (date.takenAfter != null)
      api.SearchFilterBranch(takenAt: api.Optional.present(api.DateFilter(lt: api.Optional.present(date.takenAfter)))),
    if (date.takenBefore != null)
      api.SearchFilterBranch(takenAt: api.Optional.present(api.DateFilter(gt: api.Optional.present(date.takenBefore)))),
  ];
}

api.AssetTypeEnum? assetTypeEnum(AssetType mediaType) {
  if (mediaType == AssetType.image) {
    return api.AssetTypeEnum.IMAGE;
  }
  if (mediaType == AssetType.video) {
    return api.AssetTypeEnum.VIDEO;
  }
  return null;
}

api.EnumFilterAssetType? typeFilter(AssetType mediaType, SearchMatchMode mode) {
  final type = assetTypeEnum(mediaType);
  if (type == null) {
    return null;
  }

  return api.EnumFilterAssetType(
    eq: mode == SearchMatchMode.include ? api.Optional.present(type) : const api.Optional.absent(),
    in_: const api.Optional.absent(),
    ne: mode == SearchMatchMode.exclude ? api.Optional.present(type) : const api.Optional.absent(),
    notIn: const api.Optional.absent(),
  );
}

api.NumberFilterNullable? ratingFilter(SearchRatingFilter rating) {
  if (!rating.isRatingSet) {
    return null;
  }

  final compares = rating.effectiveCompares;
  final value = rating.rating.unwrapOrNull?.toDouble();
  final less = compares.contains(SearchRatingCompare.less);
  final equal = compares.contains(SearchRatingCompare.equal);
  final greater = compares.contains(SearchRatingCompare.greater);

  if (less && equal && greater) {
    return null;
  }

  if (value == null) {
    if (equal && !less && !greater) {
      return api.NumberFilterNullable(
        eq: api.Optional.present(null),
        in_: const api.Optional.absent(),
        ne: const api.Optional.absent(),
        notIn: const api.Optional.absent(),
      );
    }
    if (!equal && (less || greater)) {
      return api.NumberFilterNullable(
        eq: const api.Optional.absent(),
        in_: const api.Optional.absent(),
        ne: api.Optional.present(null),
        notIn: const api.Optional.absent(),
      );
    }
    return null;
  }

  if (equal && !less && !greater) {
    return api.NumberFilterNullable(
      eq: api.Optional.present(value),
      in_: const api.Optional.absent(),
      ne: const api.Optional.absent(),
      notIn: const api.Optional.absent(),
    );
  }
  if (greater && !less && !equal) {
    return api.NumberFilterNullable(
      eq: const api.Optional.absent(),
      gt: api.Optional.present(value),
      in_: const api.Optional.absent(),
      ne: const api.Optional.absent(),
      notIn: const api.Optional.absent(),
    );
  }
  if (less && !greater && !equal) {
    return api.NumberFilterNullable(
      eq: const api.Optional.absent(),
      lt: api.Optional.present(value),
      in_: const api.Optional.absent(),
      ne: const api.Optional.absent(),
      notIn: const api.Optional.absent(),
    );
  }
  if (equal && greater && !less) {
    return api.NumberFilterNullable(
      eq: const api.Optional.absent(),
      gte: api.Optional.present(value),
      in_: const api.Optional.absent(),
      ne: const api.Optional.absent(),
      notIn: const api.Optional.absent(),
    );
  }
  if (equal && less && !greater) {
    return api.NumberFilterNullable(
      eq: const api.Optional.absent(),
      lte: api.Optional.present(value),
      in_: const api.Optional.absent(),
      ne: const api.Optional.absent(),
      notIn: const api.Optional.absent(),
    );
  }
  if (less && greater && !equal) {
    return api.NumberFilterNullable(
      eq: const api.Optional.absent(),
      in_: const api.Optional.absent(),
      ne: api.Optional.present(value),
      notIn: const api.Optional.absent(),
    );
  }

  return null;
}

({List<String> included, List<String> excluded}) personIdsForFilter(
  SearchFilter filter, {
  List<String> allPersonIds = const [],
}) {
  final included = [
    for (final selection in filter.people)
      if (selection.mode == SearchMatchMode.include) selection.person.id,
  ];
  final excluded = [
    for (final selection in filter.people)
      if (selection.mode == SearchMatchMode.exclude) selection.person.id,
  ];

  if (filter.onlyThisPerson && included.length == 1) {
    final keep = included.first;
    excluded.addAll(allPersonIds.where((id) => id != keep && !excluded.contains(id)));
  }

  return (included: included, excluded: excluded);
}

/// Builds the OpenAPI structured search filter. Unused operators stay absent so the
/// generated client does not send empty arrays that the server rejects.
api.SearchFilter toStructuredSearchFilter(SearchFilter filter, {List<String> allPersonIds = const []}) {
  final people = personIdsForFilter(filter, allPersonIds: allPersonIds);
  final includedAlbums = [
    for (final selection in filter.albums)
      if (selection.mode == SearchMatchMode.include) selection.album.id,
  ];
  final excludedAlbums = [
    for (final selection in filter.albums)
      if (selection.mode == SearchMatchMode.exclude) selection.album.id,
    ...filter.resolvedExcludedAccessAlbumIds,
  ];
  final accessAlbums = filter.resolvedAccessAlbumIds;
  final includedTags = [
    for (final selection in filter.tags ?? const <SearchTagSelection>{})
      if (selection.mode == SearchMatchMode.include) selection.tag.id,
  ];
  final excludedTags = [
    for (final selection in filter.tags ?? const <SearchTagSelection>{})
      if (selection.mode == SearchMatchMode.exclude) selection.tag.id,
  ];
  final dateBranches = excludedDateBranches(filter.date);
  final visibility = filter.isArchive ? api.AssetVisibility.archive : api.AssetVisibility.timeline;

  return api.SearchFilter(
    albumIds: _optional(idsFilter(all: includedAlbums, any: accessAlbums, none: excludedAlbums)),
    city: filter.location.city != null
        ? api.Optional.present(stringEqualsOrNot(filter.location.city!, filter.location.mode))
        : const api.Optional.absent(),
    state: filter.location.city == null && filter.location.state != null
        ? api.Optional.present(stringEqualsOrNot(filter.location.state!, filter.location.mode))
        : const api.Optional.absent(),
    country: filter.location.city == null && filter.location.state == null && filter.location.country != null
        ? api.Optional.present(stringEqualsOrNot(filter.location.country!, filter.location.mode))
        : const api.Optional.absent(),
    description: _optional(patternContains(filter.description, filter.descriptionMode)),
    hasAlbums: switch (filter.inAlbumFilter) {
      SearchDisplayMode.include => api.Optional.present(api.BoolFilter(eq: true)),
      SearchDisplayMode.exclude => api.Optional.present(api.BoolFilter(eq: false)),
      SearchDisplayMode.off => const api.Optional.absent(),
    },
    hasPeople: filter.noPeople ? api.Optional.present(api.BoolFilter(eq: false)) : const api.Optional.absent(),
    isFavorite: switch (filter.favoriteFilter) {
      SearchDisplayMode.include => api.Optional.present(api.BoolFilter(eq: true)),
      SearchDisplayMode.exclude => api.Optional.present(api.BoolFilter(eq: false)),
      SearchDisplayMode.off => const api.Optional.absent(),
    },
    make: filter.camera.model == null && filter.camera.make != null
        ? api.Optional.present(stringEqualsOrNot(filter.camera.make!, filter.camera.mode))
        : const api.Optional.absent(),
    model: filter.camera.model != null
        ? api.Optional.present(stringEqualsOrNot(filter.camera.model!, filter.camera.mode))
        : const api.Optional.absent(),
    ocr: filter.ocr == null || filter.ocr!.isEmpty
        ? const api.Optional.absent()
        : api.Optional.present(api.StringSimilarityFilter(matches: filter.ocr!)),
    or: dateBranches.isEmpty ? const api.Optional.absent() : api.Optional.present(dateBranches),
    originalFileName: _optional(patternContains(filter.filename, filter.filenameMode)),
    personIds: filter.noPeople
        ? const api.Optional.absent()
        : _optional(idsFilter(all: people.included, none: people.excluded)),
    rating: _optional(ratingFilter(filter.rating)),
    tagIds: _optional(idsFilter(all: includedTags, none: excludedTags)),
    takenAt: _optional(includedTakenAt(filter.date)),
    type: _optional(typeFilter(filter.mediaType, filter.mediaTypeMode)),
    visibility: api.Optional.present(
      api.EnumFilterAssetVisibility(
        eq: api.Optional.present(visibility),
        in_: const api.Optional.absent(),
        notIn: const api.Optional.absent(),
      ),
    ),
  );
}

api.Optional<T> _optional<T>(T? value) => value == null ? const api.Optional.absent() : api.Optional.present(value);
