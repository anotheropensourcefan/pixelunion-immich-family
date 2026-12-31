import 'package:immich_mobile/models/search/search_filter.model.dart';
import 'package:immich_mobile/utils/auto_album_filter_codec.dart';

class AutoAlbumRecord {
  final String albumId;
  final SearchFilter filter;
  final bool keepManualAdds;
  final Set<String> manualAddIds;
  final Set<String> manualExcludeIds;
  final Set<String> autoAddedIds;
  final Set<String> lastMatchIds;

  const AutoAlbumRecord({
    required this.albumId,
    required this.filter,
    this.keepManualAdds = false,
    this.manualAddIds = const {},
    this.manualExcludeIds = const {},
    this.autoAddedIds = const {},
    this.lastMatchIds = const {},
  });

  AutoAlbumRecord copyWith({
    SearchFilter? filter,
    bool? keepManualAdds,
    Set<String>? manualAddIds,
    Set<String>? manualExcludeIds,
    Set<String>? autoAddedIds,
    Set<String>? lastMatchIds,
  }) {
    return AutoAlbumRecord(
      albumId: albumId,
      filter: filter ?? this.filter,
      keepManualAdds: keepManualAdds ?? this.keepManualAdds,
      manualAddIds: manualAddIds ?? this.manualAddIds,
      manualExcludeIds: manualExcludeIds ?? this.manualExcludeIds,
      autoAddedIds: autoAddedIds ?? this.autoAddedIds,
      lastMatchIds: lastMatchIds ?? this.lastMatchIds,
    );
  }

  Map<String, dynamic> toJson() => {
    'albumId': albumId,
    'filter': encodeSearchFilter(filter),
    'keepManualAdds': keepManualAdds,
    'manualAddIds': manualAddIds.toList(),
    'manualExcludeIds': manualExcludeIds.toList(),
    'autoAddedIds': autoAddedIds.toList(),
    'lastMatchIds': lastMatchIds.toList(),
  };

  factory AutoAlbumRecord.fromJson(Map<String, dynamic> json) {
    return AutoAlbumRecord(
      albumId: json['albumId'] as String,
      filter: decodeSearchFilter(Map<String, dynamic>.from(json['filter'] as Map)),
      keepManualAdds: json['keepManualAdds'] as bool? ?? false,
      manualAddIds: _stringSet(json['manualAddIds']),
      manualExcludeIds: _stringSet(json['manualExcludeIds']),
      autoAddedIds: _stringSet(json['autoAddedIds']),
      lastMatchIds: _stringSet(json['lastMatchIds']),
    );
  }
}

Set<String> _stringSet(Object? value) {
  if (value is! List) {
    return {};
  }
  return {for (final item in value) item as String};
}
