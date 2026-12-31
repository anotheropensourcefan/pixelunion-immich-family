import 'package:immich_mobile/domain/models/album/album.model.dart';
import 'package:immich_mobile/domain/models/user.model.dart';
import 'package:immich_mobile/utils/album_access.utils.dart';

class AssetShareOverlay {
  final List<UserDto> people;
  final List<String> albumNames;

  const AssetShareOverlay({required this.people, required this.albumNames});

  static const empty = AssetShareOverlay(people: [], albumNames: []);

  bool get isEmpty => people.isEmpty && albumNames.isEmpty;
}

/// Builds overlay data from locally synced albums and [remoteAlbumUser] members.
/// An album counts as shared when it has more than one member.
AssetShareOverlay buildAssetShareOverlay({
  required List<RemoteAlbum> albums,
  required Map<String, List<AlbumMember>> membersByAlbumId,
}) {
  if (albums.isEmpty) {
    return AssetShareOverlay.empty;
  }

  final sharedAlbums = <RemoteAlbum>[];
  final membersByUserId = <String, AlbumMember>{};

  for (final album in albums) {
    final members = membersByAlbumId[album.id] ?? const <AlbumMember>[];
    if (members.length <= 1) {
      continue;
    }

    sharedAlbums.add(album);
    for (final member in members) {
      final existing = membersByUserId[member.user.id];
      if (existing == null || (member.role == AlbumUserRole.owner && existing.role != AlbumUserRole.owner)) {
        membersByUserId[member.user.id] = member;
      }
    }
  }

  if (sharedAlbums.isEmpty) {
    return AssetShareOverlay.empty;
  }

  final people = membersByUserId.values.toList()..sort(compareAlbumMembers);
  sharedAlbums.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));

  return AssetShareOverlay(
    people: [for (final member in people) member.user],
    albumNames: [for (final album in sharedAlbums) album.name],
  );
}
