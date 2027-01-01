import 'package:immich_mobile/domain/models/album/album.model.dart';
import 'package:immich_mobile/domain/models/user.model.dart';
import 'package:immich_mobile/domain/services/remote_album.service.dart';
import 'package:immich_mobile/domain/utils/subalbum_name.dart';
import 'package:logging/logging.dart';

/// Creates missing `{parent}` albums so `{parent} > {album}` names can nest.
/// Parent albums are independent: sharing and roles are not copied.
class SubalbumService {
  static final _logger = Logger('SubalbumService');

  final RemoteAlbumService _albumService;

  const SubalbumService(this._albumService);

  /// Creates any album whose name is a missing parent path. Returns true when
  /// at least one parent album was created.
  Future<bool> ensureMissingParents({
    required List<RemoteAlbum> albums,
    required UserDto owner,
    bool Function(RemoteAlbum album)? skip,
  }) async {
    final considered = [
      for (final album in albums)
        if (skip == null || !skip(album)) album,
    ];
    final missing = SubalbumName.missingParentNames(
      considered,
      existingNames: albums.map((album) => album.name),
    );
    if (missing.isEmpty) {
      return false;
    }

    var created = false;
    for (final name in missing) {
      try {
        await _albumService.createAlbum(title: name, owner: owner, assetIds: const []);
        created = true;
      } catch (error, stack) {
        _logger.warning('Failed to create missing parent album "$name"', error, stack);
      }
    }

    return created;
  }
}
