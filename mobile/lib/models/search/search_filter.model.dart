import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:immich_mobile/domain/models/album/album.model.dart';
import 'package:immich_mobile/domain/models/asset/base_asset.model.dart';
import 'package:immich_mobile/domain/models/person.model.dart';
import 'package:immich_mobile/domain/models/tag.model.dart';
import 'package:immich_mobile/utils/option.dart';

part 'search_filter.model.freezed.dart';

enum SearchMatchMode { include, exclude }

enum SearchDisplayMode { off, include, exclude }

enum SearchRatingCompare { less, equal, greater }

@freezed
abstract class SearchPersonSelection with _$SearchPersonSelection {
  const factory SearchPersonSelection({
    required Person person,
    @Default(SearchMatchMode.include) SearchMatchMode mode,
  }) = _SearchPersonSelection;
}

@freezed
abstract class SearchAlbumSelection with _$SearchAlbumSelection {
  const factory SearchAlbumSelection({
    required RemoteAlbum album,
    @Default(SearchMatchMode.include) SearchMatchMode mode,
  }) = _SearchAlbumSelection;
}

@freezed
abstract class SearchTagSelection with _$SearchTagSelection {
  const factory SearchTagSelection({required Tag tag, @Default(SearchMatchMode.include) SearchMatchMode mode}) =
      _SearchTagSelection;
}

@freezed
abstract class SearchLocationFilter with _$SearchLocationFilter {
  const SearchLocationFilter._();

  const factory SearchLocationFilter({
    String? country,
    String? state,
    String? city,
    @Default(SearchMatchMode.include) SearchMatchMode mode,
  }) = _SearchLocationFilter;

  bool get isSet => country != null || state != null || city != null;
}

@freezed
abstract class SearchCameraFilter with _$SearchCameraFilter {
  const SearchCameraFilter._();

  const factory SearchCameraFilter({
    String? make,
    String? model,
    @Default(SearchMatchMode.include) SearchMatchMode mode,
  }) = _SearchCameraFilter;

  bool get isSet => make != null || model != null;
}

@freezed
abstract class SearchDateFilter with _$SearchDateFilter {
  const SearchDateFilter._();

  const factory SearchDateFilter({
    DateTime? takenBefore,
    DateTime? takenAfter,
    @Default(SearchMatchMode.include) SearchMatchMode mode,
    @Default(SearchDisplayMode.off) SearchDisplayMode archive,
  }) = _SearchDateFilter;

  bool get isSet => takenBefore != null || takenAfter != null;

  bool get isArchiveSet => archive != SearchDisplayMode.off;
}

@freezed
abstract class SearchRatingFilter with _$SearchRatingFilter {
  const SearchRatingFilter._();

  /// [rating]: none = no filter; some(null) = filter for unrated; some(1-5) = filter for that rating
  const factory SearchRatingFilter({
    @Default(Option.none()) Option<int?> rating,
    @Default(SearchMatchMode.include) SearchMatchMode mode,
    @Default(<SearchRatingCompare>{}) Set<SearchRatingCompare> compares,
    @Default(SearchDisplayMode.off) SearchDisplayMode favorite,
  }) = _SearchRatingFilter;

  Set<SearchRatingCompare> get effectiveCompares {
    if (compares.isNotEmpty) {
      return compares;
    }
    if (rating.isNone) {
      return const {};
    }
    return mode == SearchMatchMode.exclude
        ? const {SearchRatingCompare.less, SearchRatingCompare.greater}
        : const {SearchRatingCompare.equal};
  }

  bool get isRatingSet => rating.isSome && effectiveCompares.isNotEmpty;

  bool get isFavoriteSet => favorite != SearchDisplayMode.off;

  bool get isSet => isRatingSet || isFavoriteSet;
}

@freezed
abstract class SearchDisplayFilters with _$SearchDisplayFilters {
  const SearchDisplayFilters._();

  const factory SearchDisplayFilters({
    @Default(SearchDisplayMode.off) SearchDisplayMode notInAlbum,
    @Default(SearchDisplayMode.off) SearchDisplayMode archive,
    @Default(SearchDisplayMode.off) SearchDisplayMode favorite,
  }) = _SearchDisplayFilters;

  bool get isNotInAlbum => notInAlbum == SearchDisplayMode.include;

  bool get isArchive => archive == SearchDisplayMode.include;

  bool get isFavorite => favorite == SearchDisplayMode.include;

  bool get isEmpty =>
      notInAlbum == SearchDisplayMode.off && archive == SearchDisplayMode.off && favorite == SearchDisplayMode.off;
}

@freezed
abstract class SearchFilter with _$SearchFilter {
  const SearchFilter._();

  const factory SearchFilter({
    String? context,
    String? filename,
    String? description,
    String? ocr,
    String? language,
    String? assetId,
    @Default(SearchMatchMode.include) SearchMatchMode filenameMode,
    @Default(SearchMatchMode.include) SearchMatchMode descriptionMode,
    Set<SearchTagSelection>? tags,
    required Set<SearchPersonSelection> people,
    @Default(<SearchAlbumSelection>{}) Set<SearchAlbumSelection> albums,
    required SearchLocationFilter location,
    required SearchCameraFilter camera,
    required SearchDateFilter date,
    required SearchRatingFilter rating,
    required SearchDisplayFilters display,
    required AssetType mediaType,
    @Default(SearchMatchMode.include) SearchMatchMode mediaTypeMode,
    @Default(false) bool onlyThisPerson,
    @Default(false) bool noPeople,
    @Default(false) bool sharedWithMe,
    String? sharedWithUserId,
    String? sharedWithUserName,
    @Default(SearchMatchMode.include) SearchMatchMode sharedWithMode,
    AlbumUserRole? iAmRole,
    @Default(SearchMatchMode.include) SearchMatchMode iAmMode,
    @Default(SearchDisplayMode.off) SearchDisplayMode inAlbum,
    @Default(<String>[]) List<String> resolvedAccessAlbumIds,
    @Default(<String>[]) List<String> resolvedExcludedAccessAlbumIds,
  }) = _SearchFilter;

  factory SearchFilter.empty({String? language}) {
    return SearchFilter(
      people: {},
      albums: {},
      location: const SearchLocationFilter(),
      camera: const SearchCameraFilter(),
      date: const SearchDateFilter(),
      display: const SearchDisplayFilters(),
      rating: const SearchRatingFilter(),
      mediaType: AssetType.other,
      language: language,
      tags: {},
    );
  }

  SearchDisplayMode get favoriteFilter =>
      rating.favorite != SearchDisplayMode.off ? rating.favorite : display.favorite;

  SearchDisplayMode get archiveFilter => date.archive != SearchDisplayMode.off ? date.archive : display.archive;

  SearchDisplayMode get inAlbumFilter {
    if (inAlbum != SearchDisplayMode.off) {
      return inAlbum;
    }
    return switch (display.notInAlbum) {
      SearchDisplayMode.include => SearchDisplayMode.exclude,
      SearchDisplayMode.exclude => SearchDisplayMode.include,
      SearchDisplayMode.off => SearchDisplayMode.off,
    };
  }

  bool get isFavorite => favoriteFilter == SearchDisplayMode.include;

  bool get isArchive => archiveFilter == SearchDisplayMode.include;

  bool get hasSharedWithFilter => sharedWithMe || sharedWithUserId != null;

  bool get hasIAmFilter => iAmRole != null;

  bool get hasAlbumAccessFilter => hasSharedWithFilter || hasIAmFilter;

  bool get isAlbumAccessOnly {
    if (!hasAlbumAccessFilter) {
      return false;
    }

    return copyWith(
      sharedWithMe: false,
      sharedWithUserId: null,
      sharedWithUserName: null,
      sharedWithMode: SearchMatchMode.include,
      iAmRole: null,
      iAmMode: SearchMatchMode.include,
      resolvedAccessAlbumIds: const <String>[],
      resolvedExcludedAccessAlbumIds: const <String>[],
    ).isEmpty;
  }

  bool get hasAccessExclude =>
      (hasSharedWithFilter && sharedWithMode == SearchMatchMode.exclude) ||
      (hasIAmFilter && iAmMode == SearchMatchMode.exclude);

  bool get isEmpty {
    return (context == null || (context != null && context!.isEmpty)) &&
        (filename == null || (filename!.isEmpty)) &&
        (description == null || (description!.isEmpty)) &&
        (assetId == null || (assetId!.isEmpty)) &&
        (ocr == null || (ocr!.isEmpty)) &&
        (tags?.isEmpty ?? true) &&
        people.isEmpty &&
        albums.isEmpty &&
        !location.isSet &&
        !camera.isSet &&
        !date.isSet &&
        archiveFilter == SearchDisplayMode.off &&
        favoriteFilter == SearchDisplayMode.off &&
        inAlbumFilter == SearchDisplayMode.off &&
        !rating.isRatingSet &&
        mediaType == AssetType.other &&
        !onlyThisPerson &&
        !noPeople &&
        !hasAlbumAccessFilter;
  }

  /// True when Search must send a structured `filter` so exclude / only-this / no-people can apply.
  bool get requiresStructuredFilter {
    if (onlyThisPerson || noPeople || hasAlbumAccessFilter || resolvedAccessAlbumIds.isNotEmpty) {
      return true;
    }
    if (resolvedExcludedAccessAlbumIds.isNotEmpty) {
      return true;
    }
    if (filenameMode == SearchMatchMode.exclude && filename != null && filename!.isNotEmpty) {
      return true;
    }
    if (descriptionMode == SearchMatchMode.exclude && description != null && description!.isNotEmpty) {
      return true;
    }
    if (people.any((selection) => selection.mode == SearchMatchMode.exclude)) {
      return true;
    }
    if (albums.any((selection) => selection.mode == SearchMatchMode.exclude)) {
      return true;
    }
    if (tags?.any((selection) => selection.mode == SearchMatchMode.exclude) ?? false) {
      return true;
    }
    if (location.isSet && location.mode == SearchMatchMode.exclude) {
      return true;
    }
    if (camera.isSet && camera.mode == SearchMatchMode.exclude) {
      return true;
    }
    if (date.isSet && date.mode == SearchMatchMode.exclude) {
      return true;
    }
    if (rating.isRatingSet && rating.effectiveCompares != const {SearchRatingCompare.equal}) {
      return true;
    }
    if (mediaType != AssetType.other && mediaTypeMode == SearchMatchMode.exclude) {
      return true;
    }
    return inAlbumFilter != SearchDisplayMode.off ||
        archiveFilter == SearchDisplayMode.exclude ||
        favoriteFilter != SearchDisplayMode.off;
  }

  SearchFilter syncedDisplay() {
    return copyWith(
      display: SearchDisplayFilters(
        notInAlbum: switch (inAlbumFilter) {
          SearchDisplayMode.include => SearchDisplayMode.exclude,
          SearchDisplayMode.exclude => SearchDisplayMode.include,
          SearchDisplayMode.off => SearchDisplayMode.off,
        },
        archive: archiveFilter,
        favorite: favoriteFilter,
      ),
      rating: rating.copyWith(favorite: favoriteFilter),
      date: date.copyWith(archive: archiveFilter),
      inAlbum: inAlbumFilter,
    );
  }
}

SearchMatchMode? nextSearchMatchMode({required SearchMatchMode? current, required SearchMatchMode pickerMode}) {
  if (current == null) {
    return pickerMode;
  }
  if (current == pickerMode) {
    return null;
  }
  return pickerMode;
}

bool searchFilterHasExtras(SearchFilter filter, SearchFilter preset) {
  return filter.syncedDisplay() != preset.syncedDisplay();
}
