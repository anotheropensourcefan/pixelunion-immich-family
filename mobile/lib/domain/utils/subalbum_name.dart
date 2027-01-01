import 'package:immich_mobile/domain/models/album/album.model.dart';

/// Client-side `{parent} > {album}` naming used to fake nested albums.
class SubalbumName {
  static const separator = ' > ';

  /// Parent path taken from the last separator, or null when the name is not nested.
  static String? parentPath(String name) {
    final index = name.lastIndexOf(separator);
    if (index <= 0) {
      return null;
    }

    final parent = name.substring(0, index).trim();
    final leaf = name.substring(index + separator.length).trim();
    if (parent.isEmpty || leaf.isEmpty) {
      return null;
    }

    return parent;
  }

  static String leafName(String name) {
    final index = name.lastIndexOf(separator);
    if (index <= 0) {
      return name;
    }

    final leaf = name.substring(index + separator.length).trim();
    return leaf.isEmpty ? name : leaf;
  }

  static String join(String parent, String leaf) => '$parent$separator$leaf';

  static bool isValidLeaf(String leaf) {
    final trimmed = leaf.trim();
    return trimmed.isNotEmpty && !trimmed.contains(separator);
  }

  static bool hasVisibleParent(String name, Iterable<String> names) {
    final parent = parentPath(name);
    return parent != null && names.contains(parent);
  }

  static bool isNested(RemoteAlbum album, List<RemoteAlbum> albums) {
    return hasVisibleParent(album.name, albums.map((item) => item.name));
  }

  /// Nested albums whose parent exists stay hidden at the top level.
  static List<RemoteAlbum> topLevelAlbums(List<RemoteAlbum> albums) {
    final names = {for (final album in albums) album.name};
    return [
      for (final album in albums)
        if (!hasVisibleParent(album.name, names)) album,
    ];
  }

  static List<RemoteAlbum> directChildren(RemoteAlbum parent, List<RemoteAlbum> albums) {
    return [
      for (final album in albums)
        if (parentPath(album.name) == parent.name) album,
    ];
  }

  static int directChildCount(RemoteAlbum parent, List<RemoteAlbum> albums) {
    return directChildren(parent, albums).length;
  }

  /// Album-list subtitle: item count, then subalbum count when the album has
  /// children, then the ownership label.
  static String listSubtitle({
    required String itemsLabel,
    required int subalbumCount,
    required String subalbumsLabel,
    required String ownershipLabel,
  }) {
    if (subalbumCount <= 0) {
      return '$itemsLabel • $ownershipLabel';
    }

    return '$itemsLabel • $subalbumsLabel • $ownershipLabel';
  }

  /// Missing `{parent}` names for nested albums, including intermediate
  /// ancestors. Parents are listed before their children so they can be
  /// created in that order.
  static List<String> missingParentNames(Iterable<RemoteAlbum> albums, {Iterable<String>? existingNames}) {
    final names = {...(existingNames ?? albums.map((album) => album.name))};
    final missing = <String>{};

    for (final album in albums) {
      var parent = parentPath(album.name);
      while (parent != null) {
        if (!names.contains(parent)) {
          missing.add(parent);
          names.add(parent);
        }
        parent = parentPath(parent);
      }
    }

    final ordered = missing.toList()
      ..sort((a, b) {
        final depth = _depth(a).compareTo(_depth(b));
        return depth != 0 ? depth : a.compareTo(b);
      });
    return ordered;
  }

  static int _depth(String name) => separator.allMatches(name).length;

  static String displayName(RemoteAlbum album, List<RemoteAlbum> albums) {
    return isNested(album, albums) ? leafName(album.name) : album.name;
  }

  static List<RemoteAlbum> descendants(String parentName, List<RemoteAlbum> albums) {
    final prefix = '$parentName$separator';
    return [
      for (final album in albums)
        if (album.name.startsWith(prefix)) album,
    ];
  }

  static String rewrittenDescendantName({
    required String descendantName,
    required String oldParent,
    required String newParent,
  }) {
    final prefix = '$oldParent$separator';
    if (!descendantName.startsWith(prefix)) {
      return descendantName;
    }

    return '$newParent$separator${descendantName.substring(prefix.length)}';
  }
}
