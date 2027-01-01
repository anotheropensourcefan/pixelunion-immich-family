import 'package:immich_mobile/domain/models/album/album.model.dart';
import 'package:immich_mobile/domain/models/asset/base_asset.model.dart';
import 'package:immich_mobile/domain/models/person.model.dart';
import 'package:immich_mobile/domain/models/tag.model.dart';
import 'package:immich_mobile/models/search/search_filter.model.dart';
import 'package:immich_mobile/utils/option.dart';

/// Album options stored in a hidden block of the album description.
class AlbumHiddenOptions {
  final List<String> syncFolders;
  final SearchFilter? filter;

  const AlbumHiddenOptions({this.syncFolders = const [], this.filter});

  bool get hasSync => syncFolders.isNotEmpty;

  bool get hasAuto => filter != null && !filter!.isEmpty;

  AlbumHiddenOptions copyWith({List<String>? syncFolders, SearchFilter? filter, bool clearFilter = false}) {
    return AlbumHiddenOptions(
      syncFolders: syncFolders ?? this.syncFolders,
      filter: clearFilter ? null : (filter ?? this.filter),
    );
  }
}

class AlbumHiddenDescription {
  static final _linePattern = RegExp(r'^---\s*(.*?)\s*---\s*$');
  static const _knownKeys = {
    'sync',
    'person',
    'favorites',
    'album',
    'tag',
    'location',
    'camera',
    'date',
    'rating',
    'media',
    'filename',
    'search-description',
    'ocr',
    'context',
    'archive',
    'in-album',
    'shared-with',
    'i-am',
    'only-this-person',
    'no-people',
    'language',
    'asset',
  };

  static String visible(String description) {
    final visibleLines = <String>[];
    for (final line in description.split('\n')) {
      if (_parseHiddenLine(line) == null) {
        visibleLines.add(line);
      }
    }
    return visibleLines.join('\n').trim();
  }

  static AlbumHiddenOptions parse(String description) {
    final syncFolders = <String>[];
    var filter = emptySearchFilter();
    var hasFilter = false;

    for (final line in description.split('\n')) {
      final parsed = _parseHiddenLine(line);
      if (parsed == null) {
        continue;
      }

      final key = parsed.key;
      final value = parsed.value;
      switch (key) {
        case 'sync':
          syncFolders.addAll(_quotedValues(value));
        case 'person':
          hasFilter = true;
          filter = filter.copyWith(people: {...filter.people, ..._parsePeople(value)});
        case 'favorites':
          hasFilter = true;
          filter = filter.copyWith(
            display: filter.display.copyWith(favorite: _displayMode(value, fallback: SearchDisplayMode.include)),
          );
        case 'album':
          hasFilter = true;
          filter = filter.copyWith(albums: {...filter.albums, ..._parseAlbums(value)});
        case 'tag':
          hasFilter = true;
          filter = filter.copyWith(tags: {...?filter.tags, ..._parseTags(value)});
        case 'location':
          hasFilter = true;
          filter = filter.copyWith(location: _parseLocation(value));
        case 'camera':
          hasFilter = true;
          filter = filter.copyWith(camera: _parseCamera(value));
        case 'date':
          hasFilter = true;
          filter = filter.copyWith(date: _parseDate(value));
        case 'rating':
          hasFilter = true;
          filter = filter.copyWith(rating: _parseRating(value));
        case 'media':
          hasFilter = true;
          filter = filter.copyWith(
            mediaType: _assetType(_firstQuotedOrBare(value)),
            mediaTypeMode: _matchModeFromPrefix(value),
          );
        case 'filename':
          hasFilter = true;
          filter = filter.copyWith(filename: _firstQuotedOrBare(value), filenameMode: _matchModeFromPrefix(value));
        case 'search-description':
          hasFilter = true;
          filter = filter.copyWith(description: _firstQuotedOrBare(value), descriptionMode: _matchModeFromPrefix(value));
        case 'ocr':
          hasFilter = true;
          filter = filter.copyWith(ocr: _firstQuotedOrBare(value));
        case 'context':
          hasFilter = true;
          filter = filter.copyWith(context: _firstQuotedOrBare(value));
        case 'archive':
          hasFilter = true;
          filter = filter.copyWith(
            display: filter.display.copyWith(archive: _displayMode(value, fallback: SearchDisplayMode.include)),
          );
        case 'in-album':
          hasFilter = true;
          final mode = _displayMode(value, fallback: SearchDisplayMode.include);
          filter = filter.copyWith(
            display: filter.display.copyWith(
              notInAlbum: mode == SearchDisplayMode.include ? SearchDisplayMode.exclude : SearchDisplayMode.include,
            ),
          );
        case 'shared-with':
          hasFilter = true;
          final name = _firstQuotedOrBare(value);
          filter = filter.copyWith(
            sharedWithMe: name.toLowerCase() == 'me' || name.isEmpty,
            sharedWithUserName: name.toLowerCase() == 'me' || name.isEmpty ? null : name,
            sharedWithUserId: _idAfterName(value),
          );
        case 'i-am':
          hasFilter = true;
          filter = filter.copyWith(iAmRole: _albumRole(_firstQuotedOrBare(value)));
        case 'only-this-person':
          hasFilter = true;
          filter = filter.copyWith(onlyThisPerson: true);
        case 'no-people':
          hasFilter = true;
          filter = filter.copyWith(noPeople: true);
        case 'language':
          hasFilter = true;
          filter = filter.copyWith(language: _firstQuotedOrBare(value));
        case 'asset':
          hasFilter = true;
          filter = filter.copyWith(assetId: _firstQuotedOrBare(value));
      }
    }

    return AlbumHiddenOptions(
      syncFolders: [
        for (final folder in syncFolders)
          if (folder.isNotEmpty) folder,
      ],
      filter: hasFilter && !filter.isEmpty ? filter : null,
    );
  }

  static String write({required String visible, required AlbumHiddenOptions options}) {
    final lines = <String>[
      if (visible.trim().isNotEmpty) visible.trim(),
      ...encodeLines(options),
    ];
    return lines.join('\n');
  }

  static List<String> encodeLines(AlbumHiddenOptions options) {
    final lines = <String>[];
    if (options.syncFolders.isNotEmpty) {
      lines.add('--- sync : ${options.syncFolders.map(_quote).join(', ')} ---');
    }

    final filter = options.filter;
    if (filter == null || filter.isEmpty) {
      return lines;
    }

    if (filter.context != null && filter.context!.isNotEmpty) {
      lines.add('--- context : ${_quote(filter.context!)} ---');
    }
    if (filter.filename != null && filter.filename!.isNotEmpty) {
      lines.add('--- filename : ${_modePrefix(filter.filenameMode)}${_quote(filter.filename!)} ---');
    }
    if (filter.description != null && filter.description!.isNotEmpty) {
      lines.add(
        '--- search-description : ${_modePrefix(filter.descriptionMode)}${_quote(filter.description!)} ---',
      );
    }
    if (filter.ocr != null && filter.ocr!.isNotEmpty) {
      lines.add('--- ocr : ${_quote(filter.ocr!)} ---');
    }
    if (filter.language != null && filter.language!.isNotEmpty) {
      lines.add('--- language : ${_quote(filter.language!)} ---');
    }
    if (filter.assetId != null && filter.assetId!.isNotEmpty) {
      lines.add('--- asset : ${_quote(filter.assetId!)} ---');
    }
    if (filter.noPeople) {
      lines.add('--- no-people ---');
    }
    if (filter.onlyThisPerson) {
      lines.add('--- only-this-person ---');
    }
    if (filter.people.isNotEmpty) {
      lines.add('--- person : ${filter.people.map(_encodePerson).join(', ')} ---');
    }
    if (filter.albums.isNotEmpty) {
      lines.add('--- album : ${filter.albums.map(_encodeAlbum).join(', ')} ---');
    }
    if (filter.tags != null && filter.tags!.isNotEmpty) {
      lines.add('--- tag : ${filter.tags!.map(_encodeTag).join(', ')} ---');
    }
    if (filter.location.isSet) {
      lines.add('--- location : ${_encodeLocation(filter.location)} ---');
    }
    if (filter.camera.isSet) {
      lines.add('--- camera : ${_encodeCamera(filter.camera)} ---');
    }
    if (filter.date.isSet) {
      lines.add('--- date : ${_encodeDate(filter.date)} ---');
    }
    if (filter.rating.rating.isSome) {
      lines.add('--- rating : ${_encodeRating(filter.rating)} ---');
    }
    if (filter.mediaType != AssetType.other) {
      lines.add('--- media : ${_modePrefix(filter.mediaTypeMode)}${filter.mediaType.name} ---');
    }
    if (filter.display.favorite != SearchDisplayMode.off) {
      lines.add(
        filter.display.favorite == SearchDisplayMode.include
            ? '--- favorites ---'
            : '--- favorites : exclude ---',
      );
    }
    if (filter.display.archive != SearchDisplayMode.off) {
      lines.add('--- archive : ${filter.display.archive.name} ---');
    }
    if (filter.display.notInAlbum != SearchDisplayMode.off) {
      final inAlbum = filter.display.notInAlbum == SearchDisplayMode.exclude
          ? SearchDisplayMode.include
          : SearchDisplayMode.exclude;
      lines.add('--- in-album : ${inAlbum.name} ---');
    }
    if (filter.sharedWithMe || filter.sharedWithUserId != null || filter.sharedWithUserName != null) {
      final name = filter.sharedWithMe ? 'me' : (filter.sharedWithUserName ?? filter.sharedWithUserId ?? 'me');
      final id = filter.sharedWithUserId;
      lines.add('--- shared-with : ${_quote(name)}${id == null ? '' : ' #$id'} ---');
    }
    if (filter.iAmRole != null) {
      lines.add('--- i-am : ${filter.iAmRole!.name} ---');
    }

    return lines;
  }

  static SearchFilter resolveFilter(
    SearchFilter filter, {
    required List<Person> people,
    required List<RemoteAlbum> albums,
    List<Tag> tags = const [],
  }) {
    return filter.copyWith(
      people: {
        for (final selection in filter.people)
          SearchPersonSelection(person: _resolvePerson(selection.person, people), mode: selection.mode),
      },
      albums: {
        for (final selection in filter.albums)
          SearchAlbumSelection(album: _resolveAlbum(selection.album, albums), mode: selection.mode),
      },
      tags: filter.tags == null
          ? null
          : {
              for (final selection in filter.tags!)
                SearchTagSelection(tag: _resolveTag(selection.tag, tags), mode: selection.mode),
            },
    );
  }

  static SearchFilter emptySearchFilter() {
    return const SearchFilter(
      people: {},
      location: SearchLocationFilter(),
      camera: SearchCameraFilter(),
      date: SearchDateFilter(),
      display: SearchDisplayFilters(),
      rating: SearchRatingFilter(),
      mediaType: AssetType.other,
    );
  }

  static ({String key, String value})? _parseHiddenLine(String line) {
    final match = _linePattern.firstMatch(line.trim());
    if (match == null) {
      return null;
    }

    final body = match.group(1)!.trim();
    if (body.isEmpty) {
      return null;
    }

    final separator = body.indexOf(':');
    final key = (separator == -1 ? body : body.substring(0, separator)).trim().toLowerCase();
    if (!_knownKeys.contains(key)) {
      return null;
    }

    final value = separator == -1 ? '' : body.substring(separator + 1).trim();
    return (key: key, value: value);
  }

  static List<String> _quotedValues(String value) {
    final matches = RegExp(r'"((?:\\.|[^"\\])*)"').allMatches(value);
    if (matches.isNotEmpty) {
      return [for (final match in matches) _unescape(match.group(1)!)];
    }
    return [
      for (final part in value.split(','))
        if (part.trim().isNotEmpty) part.trim(),
    ];
  }

  static Set<SearchPersonSelection> _parsePeople(String value) {
    return {
      for (final item in _parseNamedSelections(value))
        SearchPersonSelection(
          person: Person(id: item.id ?? item.name, name: item.name),
          mode: item.mode,
        ),
    };
  }

  static Set<SearchAlbumSelection> _parseAlbums(String value) {
    return {
      for (final item in _parseNamedSelections(value, defaultMode: SearchMatchMode.include))
        SearchAlbumSelection(album: _stubAlbum(id: item.id ?? item.name, name: item.name), mode: item.mode),
    };
  }

  static Set<SearchTagSelection> _parseTags(String value) {
    return {
      for (final item in _parseNamedSelections(value))
        SearchTagSelection(tag: Tag(id: item.id ?? item.name, value: item.name), mode: item.mode),
    };
  }

  static List<({String name, String? id, SearchMatchMode mode})> _parseNamedSelections(
    String value, {
    SearchMatchMode defaultMode = SearchMatchMode.include,
  }) {
    final items = <({String name, String? id, SearchMatchMode mode})>[];
    final pattern = RegExp(
      r'(?:(include|exclude)\s+)?"((?:\\.|[^"\\])*)"(?:\s+#([^\s,]+))?',
      caseSensitive: false,
    );
    for (final match in pattern.allMatches(value)) {
      items.add((
        name: _unescape(match.group(2)!),
        id: match.group(3),
        mode: match.group(1) == null ? defaultMode : _matchMode(match.group(1)),
      ));
    }
    if (items.isEmpty) {
      for (final name in _quotedValues(value)) {
        items.add((name: name, id: null, mode: defaultMode));
      }
    }
    return items;
  }

  static SearchLocationFilter _parseLocation(String value) {
    return SearchLocationFilter(
      country: _namedField(value, 'country'),
      state: _namedField(value, 'state'),
      city: _namedField(value, 'city') ?? (value.contains(':') ? null : _firstQuotedOrBare(value)),
      mode: _matchModeFromPrefix(value),
    );
  }

  static SearchCameraFilter _parseCamera(String value) {
    return SearchCameraFilter(
      make: _namedField(value, 'make'),
      model: _namedField(value, 'model') ?? (value.contains('make') ? null : _firstQuotedOrBare(value)),
      mode: _matchModeFromPrefix(value),
    );
  }

  static SearchDateFilter _parseDate(String value) {
    return SearchDateFilter(
      takenAfter: _dateField(value, 'after'),
      takenBefore: _dateField(value, 'before'),
      mode: _matchModeFromPrefix(value),
    );
  }

  static SearchRatingFilter _parseRating(String value) {
    final bare = _firstQuotedOrBare(value.replaceFirst(RegExp(r'^(include|exclude)\s+', caseSensitive: false), ''));
    final rating = bare.toLowerCase() == 'unrated' || bare.isEmpty ? null : int.tryParse(bare);
    return SearchRatingFilter(rating: Option.some(rating), mode: _matchModeFromPrefix(value));
  }

  static String _encodePerson(SearchPersonSelection selection) {
    return '${selection.mode.name} ${_quote(selection.person.name)} #${selection.person.id}';
  }

  static String _encodeAlbum(SearchAlbumSelection selection) {
    final prefix = selection.mode == SearchMatchMode.include ? '' : '${selection.mode.name} ';
    return '$prefix${_quote(selection.album.name)} #${selection.album.id}';
  }

  static String _encodeTag(SearchTagSelection selection) {
    return '${selection.mode.name} ${_quote(selection.tag.value)} #${selection.tag.id}';
  }

  static String _encodeLocation(SearchLocationFilter location) {
    return [
      _modePrefix(location.mode).trim(),
      if (location.country != null) 'country ${_quote(location.country!)}',
      if (location.state != null) 'state ${_quote(location.state!)}',
      if (location.city != null) 'city ${_quote(location.city!)}',
    ].where((part) => part.isNotEmpty).join(' ');
  }

  static String _encodeCamera(SearchCameraFilter camera) {
    return [
      _modePrefix(camera.mode).trim(),
      if (camera.make != null) 'make ${_quote(camera.make!)}',
      if (camera.model != null) 'model ${_quote(camera.model!)}',
    ].where((part) => part.isNotEmpty).join(' ');
  }

  static String _encodeDate(SearchDateFilter date) {
    return [
      _modePrefix(date.mode).trim(),
      if (date.takenAfter != null) 'after ${_quote(date.takenAfter!.toIso8601String())}',
      if (date.takenBefore != null) 'before ${_quote(date.takenBefore!.toIso8601String())}',
    ].where((part) => part.isNotEmpty).join(' ');
  }

  static String _encodeRating(SearchRatingFilter rating) {
    final value = rating.rating.unwrapOrNull;
    return '${_modePrefix(rating.mode)}${value ?? 'unrated'}';
  }

  static String _modePrefix(SearchMatchMode mode) => mode == SearchMatchMode.exclude ? 'exclude ' : '';

  static SearchMatchMode _matchModeFromPrefix(String value) {
    return value.trimLeft().toLowerCase().startsWith('exclude') ? SearchMatchMode.exclude : SearchMatchMode.include;
  }

  static SearchMatchMode _matchMode(String? value) {
    return value?.toLowerCase() == 'exclude' ? SearchMatchMode.exclude : SearchMatchMode.include;
  }

  static SearchDisplayMode _displayMode(String value, {required SearchDisplayMode fallback}) {
    final normalized = value.trim().toLowerCase();
    if (normalized.isEmpty) {
      return fallback;
    }
    if (normalized.startsWith('exclude')) {
      return SearchDisplayMode.exclude;
    }
    if (normalized.startsWith('include')) {
      return SearchDisplayMode.include;
    }
    return fallback;
  }

  static String? _namedField(String value, String field) {
    final match = RegExp('$field\\s+"((?:\\\\.|[^"\\\\])*)"', caseSensitive: false).firstMatch(value);
    return match == null ? null : _unescape(match.group(1)!);
  }

  static DateTime? _dateField(String value, String field) {
    final raw = _namedField(value, field);
    return raw == null ? null : DateTime.tryParse(raw);
  }

  static String _firstQuotedOrBare(String value) {
    final quoted = _quotedValues(value);
    if (quoted.isNotEmpty) {
      return quoted.first;
    }
    return value.replaceFirst(RegExp(r'^(include|exclude)\s+', caseSensitive: false), '').trim();
  }

  static String? _idAfterName(String value) {
    final match = RegExp(r'#([^\s,]+)').firstMatch(value);
    return match?.group(1);
  }

  static AssetType _assetType(String value) {
    return AssetType.values.firstWhere((type) => type.name == value, orElse: () => AssetType.other);
  }

  static AlbumUserRole? _albumRole(String value) {
    for (final role in AlbumUserRole.values) {
      if (role.name == value) {
        return role;
      }
    }
    return null;
  }

  static Person _resolvePerson(Person person, List<Person> people) {
    for (final candidate in people) {
      if (candidate.id == person.id) {
        return candidate;
      }
    }
    for (final candidate in people) {
      if (candidate.name == person.name) {
        return candidate;
      }
    }
    return person;
  }

  static RemoteAlbum _resolveAlbum(RemoteAlbum album, List<RemoteAlbum> albums) {
    for (final candidate in albums) {
      if (candidate.id == album.id) {
        return candidate;
      }
    }
    for (final candidate in albums) {
      if (candidate.name == album.name) {
        return candidate;
      }
    }
    return album;
  }

  static Tag _resolveTag(Tag tag, List<Tag> tags) {
    for (final candidate in tags) {
      if (candidate.id == tag.id) {
        return candidate;
      }
    }
    for (final candidate in tags) {
      if (candidate.value == tag.value) {
        return candidate;
      }
    }
    return tag;
  }

  static RemoteAlbum _stubAlbum({required String id, required String name}) {
    final epoch = DateTime.fromMillisecondsSinceEpoch(0);
    return RemoteAlbum(
      id: id,
      name: name,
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

  static String _quote(String value) => '"${value.replaceAll(r'\', r'\\').replaceAll('"', r'\"')}"';

  static String _unescape(String value) => value.replaceAll(r'\"', '"').replaceAll(r'\\', r'\');
}
