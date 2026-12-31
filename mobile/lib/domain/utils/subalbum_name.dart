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
