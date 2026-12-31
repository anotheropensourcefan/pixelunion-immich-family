import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:immich_mobile/domain/models/album/album.model.dart';
import 'package:immich_mobile/domain/models/asset/base_asset.model.dart';
import 'package:immich_mobile/domain/models/person.model.dart';
import 'package:immich_mobile/domain/models/tag.model.dart';
import 'package:immich_mobile/utils/option.dart';

part 'search_filter.model.freezed.dart';

enum SearchMatchMode { include, exclude }

enum SearchDisplayMode { off, include, exclude }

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
  }) = _SearchDateFilter;

  bool get isSet => takenBefore != null || takenAfter != null;
}

@freezed
abstract class SearchRatingFilter with _$SearchRatingFilter {
  const SearchRatingFilter._();

  /// [rating]: none = no filter; some(null) = filter for unrated; some(1-5) = filter for that rating
  // TODO(agg23): Switch to enum
  const factory SearchRatingFilter({
    @Default(Option.none()) Option<int?> rating,
    @Default(SearchMatchMode.include) SearchMatchMode mode,
  }) = _SearchRatingFilter;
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
    AlbumUserRole? iAmRole,
    @Default(<String>[]) List<String> resolvedAccessAlbumIds,
  }) = _SearchFilter;

  bool get hasAlbumAccessFilter => sharedWithMe || sharedWithUserId != null || iAmRole != null;

  bool get isAlbumAccessOnly {
    if (!hasAlbumAccessFilter) {
      return false;
    }

    return copyWith(
      sharedWithMe: false,
      sharedWithUserId: null,
      sharedWithUserName: null,
      iAmRole: null,
      resolvedAccessAlbumIds: const <String>[],
    ).isEmpty;
  }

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
        display.isEmpty &&
        rating.rating.isNone &&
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
    if (rating.rating.isSome && rating.mode == SearchMatchMode.exclude) {
      return true;
    }
    if (mediaType != AssetType.other && mediaTypeMode == SearchMatchMode.exclude) {
      return true;
    }
    return display.notInAlbum == SearchDisplayMode.exclude ||
        display.archive == SearchDisplayMode.exclude ||
        display.favorite == SearchDisplayMode.exclude;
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
