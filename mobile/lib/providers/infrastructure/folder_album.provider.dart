import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:immich_mobile/domain/services/folder_album.service.dart';
import 'package:immich_mobile/domain/services/sync_linked_album.service.dart';
import 'package:immich_mobile/providers/infrastructure/album.provider.dart';
import 'package:immich_mobile/providers/infrastructure/db.provider.dart';
import 'package:immich_mobile/providers/infrastructure/platform.provider.dart';

final folderAlbumServiceProvider = Provider((ref) {
  final db = ref.watch(driftProvider);
  return FolderAlbumService(
    db.localAlbumRepository,
    db.localAssetRepository,
    ref.watch(syncLinkedAlbumServiceProvider),
    ref.watch(remoteAlbumServiceProvider),
    ref.watch(nativeSyncApiProvider),
  );
});
