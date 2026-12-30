import 'package:flutter/foundation.dart';
import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:immich_mobile/domain/models/user.model.dart';

part 'album.model.freezed.dart';

enum AlbumAssetOrder {
  // do not change this order!
  asc,
  desc,
}

enum AlbumUserRole {
  // do not change this order!
  editor,
  viewer,
  owner,
}

class AlbumMember {
  final UserDto user;
  final AlbumUserRole role;

  const AlbumMember({required this.user, required this.role});
}

class AlbumAccessIndex {
  final Map<String, List<AlbumMember>> membersByAlbumId;

  const AlbumAccessIndex(this.membersByAlbumId);

  List<AlbumMember> membersOf(String albumId) => membersByAlbumId[albumId] ?? const [];

  AlbumUserRole? roleOf(String albumId, String userId) {
    for (final member in membersOf(albumId)) {
      if (member.user.id == userId) {
        return member.role;
      }
    }
    return null;
  }

  bool containsUser(String albumId, String userId) => roleOf(albumId, userId) != null;
}

// Model for an album stored in the server
@freezed
abstract class RemoteAlbum with _$RemoteAlbum {
  const factory RemoteAlbum({
    required String id,
    required String name,
    required String ownerId,
    required String description,
    required DateTime createdAt,
    required DateTime updatedAt,
    String? thumbnailAssetId,
    required bool isActivityEnabled,
    required AlbumAssetOrder order,
    required int assetCount,
    required String ownerName,
    required bool isShared,
  }) = _RemoteAlbum;
}
