import 'package:immich_mobile/domain/models/album/album.model.dart';
import 'package:immich_mobile/generated/translations.g.dart';

String albumUserRoleLabel(Translations translations, AlbumUserRole role) {
  return switch (role) {
    AlbumUserRole.owner => translations.owner,
    AlbumUserRole.editor => translations.role_editor,
    AlbumUserRole.viewer => translations.role_viewer,
  };
}

int compareAlbumMembers(AlbumMember a, AlbumMember b) {
  if (a.role == AlbumUserRole.owner && b.role != AlbumUserRole.owner) {
    return -1;
  }
  if (b.role == AlbumUserRole.owner && a.role != AlbumUserRole.owner) {
    return 1;
  }
  return a.user.name.toLowerCase().compareTo(b.user.name.toLowerCase());
}
