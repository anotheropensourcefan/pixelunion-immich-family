import 'package:immich_mobile/domain/models/album/album.model.dart';
import 'package:immich_mobile/domain/models/asset/base_asset.model.dart';
import 'package:immich_mobile/domain/models/person.model.dart';
import 'package:immich_mobile/domain/models/tag.model.dart';
import 'package:immich_mobile/models/search/search_filter.model.dart';
import 'package:immich_mobile/utils/option.dart';

Map<String, dynamic> encodeSearchFilter(SearchFilter filter) {
  return {
    'context': filter.context,
    'filename': filter.filename,
    'description': filter.description,
    'ocr': filter.ocr,
    'language': filter.language,
    'assetId': filter.assetId,
    'filenameMode': filter.filenameMode.name,
    'descriptionMode': filter.descriptionMode.name,
    'tags': [
      for (final selection in filter.tags ?? const <SearchTagSelection>{})
        {'id': selection.tag.id, 'value': selection.tag.value, 'mode': selection.mode.name},
    ],
    'people': [
      for (final selection in filter.people)
        {'id': selection.person.id, 'name': selection.person.name, 'mode': selection.mode.name},
    ],
    'albums': [
      for (final selection in filter.albums)
        {'id': selection.album.id, 'name': selection.album.name, 'mode': selection.mode.name},
    ],
    'location': {
      'country': filter.location.country,
      'state': filter.location.state,
      'city': filter.location.city,
      'mode': filter.location.mode.name,
    },
    'camera': {'make': filter.camera.make, 'model': filter.camera.model, 'mode': filter.camera.mode.name},
    'date': {
      'takenBefore': filter.date.takenBefore?.toIso8601String(),
      'takenAfter': filter.date.takenAfter?.toIso8601String(),
      'mode': filter.date.mode.name,
    },
    'rating': {
      'hasValue': filter.rating.rating.isSome,
      'value': filter.rating.rating.unwrapOrNull,
      'mode': filter.rating.mode.name,
    },
    'display': {
      'notInAlbum': filter.display.notInAlbum.name,
      'archive': filter.display.archive.name,
      'favorite': filter.display.favorite.name,
    },
    'mediaType': filter.mediaType.name,
    'mediaTypeMode': filter.mediaTypeMode.name,
    'onlyThisPerson': filter.onlyThisPerson,
    'noPeople': filter.noPeople,
    'sharedWithMe': filter.sharedWithMe,
    'sharedWithUserId': filter.sharedWithUserId,
    'sharedWithUserName': filter.sharedWithUserName,
    'iAmRole': filter.iAmRole?.name,
    'resolvedAccessAlbumIds': filter.resolvedAccessAlbumIds,
  };
}

SearchFilter decodeSearchFilter(Map<String, dynamic> json) {
  final location = Map<String, dynamic>.from(json['location'] as Map? ?? const {});
  final camera = Map<String, dynamic>.from(json['camera'] as Map? ?? const {});
  final date = Map<String, dynamic>.from(json['date'] as Map? ?? const {});
  final rating = Map<String, dynamic>.from(json['rating'] as Map? ?? const {});
  final display = Map<String, dynamic>.from(json['display'] as Map? ?? const {});

  return SearchFilter(
    context: json['context'] as String?,
    filename: json['filename'] as String?,
    description: json['description'] as String?,
    ocr: json['ocr'] as String?,
    language: json['language'] as String?,
    assetId: json['assetId'] as String?,
    filenameMode: _matchMode(json['filenameMode']),
    descriptionMode: _matchMode(json['descriptionMode']),
    tags: {
      for (final item in json['tags'] as List? ?? const [])
        SearchTagSelection(
          tag: Tag(id: (item as Map)['id'] as String, value: item['value'] as String? ?? ''),
          mode: _matchMode(item['mode']),
        ),
    },
    people: {
      for (final item in json['people'] as List? ?? const [])
        SearchPersonSelection(
          person: Person(id: (item as Map)['id'] as String, name: item['name'] as String? ?? ''),
          mode: _matchMode(item['mode']),
        ),
    },
    albums: {
      for (final item in json['albums'] as List? ?? const [])
        SearchAlbumSelection(album: _stubAlbum(item as Map), mode: _matchMode(item['mode'])),
    },
    location: SearchLocationFilter(
      country: location['country'] as String?,
      state: location['state'] as String?,
      city: location['city'] as String?,
      mode: _matchMode(location['mode']),
    ),
    camera: SearchCameraFilter(
      make: camera['make'] as String?,
      model: camera['model'] as String?,
      mode: _matchMode(camera['mode']),
    ),
    date: SearchDateFilter(
      takenBefore: _date(date['takenBefore']),
      takenAfter: _date(date['takenAfter']),
      mode: _matchMode(date['mode']),
    ),
    rating: SearchRatingFilter(
      rating: rating['hasValue'] == true ? Option<int?>.some(rating['value'] as int?) : const Option.none(),
      mode: _matchMode(rating['mode']),
    ),
    display: SearchDisplayFilters(
      notInAlbum: _displayMode(display['notInAlbum']),
      archive: _displayMode(display['archive']),
      favorite: _displayMode(display['favorite']),
    ),
    mediaType: _assetType(json['mediaType']),
    mediaTypeMode: _matchMode(json['mediaTypeMode']),
    onlyThisPerson: json['onlyThisPerson'] as bool? ?? false,
    noPeople: json['noPeople'] as bool? ?? false,
    sharedWithMe: json['sharedWithMe'] as bool? ?? false,
    sharedWithUserId: json['sharedWithUserId'] as String?,
    sharedWithUserName: json['sharedWithUserName'] as String?,
    iAmRole: _albumRole(json['iAmRole']),
    resolvedAccessAlbumIds: [for (final id in json['resolvedAccessAlbumIds'] as List? ?? const []) id as String],
  );
}

AlbumUserRole? _albumRole(Object? value) {
  if (value is! String) {
    return null;
  }
  for (final role in AlbumUserRole.values) {
    if (role.name == value) {
      return role;
    }
  }
  return null;
}

SearchMatchMode _matchMode(Object? value) {
  return SearchMatchMode.values.firstWhere((mode) => mode.name == value, orElse: () => SearchMatchMode.include);
}

SearchDisplayMode _displayMode(Object? value) {
  return SearchDisplayMode.values.firstWhere((mode) => mode.name == value, orElse: () => SearchDisplayMode.off);
}

AssetType _assetType(Object? value) {
  return AssetType.values.firstWhere((type) => type.name == value, orElse: () => AssetType.other);
}

DateTime? _date(Object? value) {
  if (value is! String || value.isEmpty) {
    return null;
  }
  return DateTime.tryParse(value);
}

RemoteAlbum _stubAlbum(Map item) {
  final epoch = DateTime.fromMillisecondsSinceEpoch(0);
  return RemoteAlbum(
    id: item['id'] as String,
    name: item['name'] as String? ?? '',
    ownerId: '',
    description: '',
    createdAt: epoch,
    updatedAt: epoch,
    isActivityEnabled: false,
    order: AlbumAssetOrder.desc,
    assetCount: 0,
    ownerName: '',
    isShared: false,
  );
}
