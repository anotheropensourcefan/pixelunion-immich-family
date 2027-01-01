import 'package:immich_mobile/data/server/api_repository.dart';
import 'package:immich_mobile/models/search/search_filter.model.dart';
import 'package:immich_mobile/models/search/structured_search_filter.dart';
import 'package:immich_mobile/utils/option.dart';
import 'package:openapi/api.dart' hide SearchFilter;

typedef LoadPersonIds = Future<List<String>> Function();

class SearchApiRepository extends ApiRepository {
  final SearchApi _api;
  final LoadPersonIds? _loadPersonIds;

  const SearchApiRepository(this._api, {LoadPersonIds? loadPersonIds}) : _loadPersonIds = loadPersonIds;

  Future<SearchResponseDto?> search(SearchFilter filter, String pageToken) async {
    final isSmart =
        (filter.context != null && filter.context!.isNotEmpty) ||
        (filter.assetId != null && filter.assetId!.isNotEmpty);

    if (isSmart && !filter.requiresStructuredFilter) {
      return _searchSmartFlat(filter, pageToken);
    }

    final allPersonIds = filter.onlyThisPerson
        ? await (_loadPersonIds?.call() ?? Future.value(const <String>[]))
        : const <String>[];
    final structured = toStructuredSearchFilter(filter, allPersonIds: allPersonIds);

    if (isSmart) {
      return _api.searchSmart(
        SmartSearchDto(
          query: filter.context == null ? const Optional.absent() : Optional.present(filter.context),
          queryAssetId: filter.assetId == null ? const Optional.absent() : Optional.present(filter.assetId),
          language: filter.language == null ? const Optional.absent() : Optional.present(filter.language),
          filter: Optional.present(structured),
          albumIds: const Optional.absent(),
          personIds: const Optional.absent(),
          tagIds: const Optional.absent(),
          size: const Optional.present(1000),
        ),
      );
    }

    return _api.searchAssets(
      MetadataSearchDto(
        filter: Optional.present(structured),
        cursor: pageToken.isEmpty ? const Optional.absent() : Optional.present(pageToken),
        albumIds: const Optional.absent(),
        personIds: const Optional.absent(),
        tagIds: const Optional.absent(),
        size: const Optional.present(1000),
      ),
    );
  }

  Future<SearchResponseDto?> _searchSmartFlat(SearchFilter filter, String pageToken) {
    final page = int.tryParse(pageToken) ?? 1;
    final type = assetTypeEnum(filter.mediaType);
    final includedPeople = [
      for (final selection in filter.people)
        if (selection.mode == SearchMatchMode.include) selection.person.id,
    ];
    final includedAlbums = [
      for (final selection in filter.albums)
        if (selection.mode == SearchMatchMode.include) selection.album.id,
    ];
    final includedTags = [
      for (final selection in filter.tags ?? const <SearchTagSelection>{})
        if (selection.mode == SearchMatchMode.include) selection.tag.id,
    ];

    return _api.searchSmart(
      SmartSearchDto(
        query: filter.context == null ? const Optional.absent() : Optional.present(filter.context),
        queryAssetId: filter.assetId == null ? const Optional.absent() : Optional.present(filter.assetId),
        language: filter.language == null ? const Optional.absent() : Optional.present(filter.language),
        country: filter.location.country == null ? const Optional.absent() : Optional.present(filter.location.country),
        state: filter.location.state == null ? const Optional.absent() : Optional.present(filter.location.state),
        city: filter.location.city == null ? const Optional.absent() : Optional.present(filter.location.city),
        make: filter.camera.make == null ? const Optional.absent() : Optional.present(filter.camera.make),
        model: filter.camera.model == null ? const Optional.absent() : Optional.present(filter.camera.model),
        takenAfter: filter.date.takenAfter == null ? const Optional.absent() : Optional.present(filter.date.takenAfter),
        takenBefore: filter.date.takenBefore == null
            ? const Optional.absent()
            : Optional.present(filter.date.takenBefore),
        visibility: Optional.present(filter.isArchive ? AssetVisibility.archive : AssetVisibility.timeline),
        rating: filter.rating.rating.toOptional(),
        isFavorite: filter.isFavorite ? const Optional.present(true) : const Optional.absent(),
        isNotInAlbum: filter.inAlbumFilter == SearchDisplayMode.exclude
            ? const Optional.present(true)
            : const Optional.absent(),
        personIds: Optional.present(includedPeople),
        tagIds: filter.tags == null ? const Optional.absent() : Optional.present(includedTags),
        albumIds: includedAlbums.isEmpty ? const Optional.absent() : Optional.present(includedAlbums),
        type: type == null ? const Optional.absent() : Optional.present(type),
        page: Optional.present(page),
        size: const Optional.present(100),
      ),
    );
  }

  Future<List<String>?> getSearchSuggestions(
    SearchSuggestionType type, {
    String? country,
    String? state,
    String? make,
    String? model,
  }) => _api.getSearchSuggestions(type, country: country, state: state, make: make, model: model);
}
