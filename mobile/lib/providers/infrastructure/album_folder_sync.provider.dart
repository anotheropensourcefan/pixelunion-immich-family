import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:immich_mobile/domain/models/album/album.model.dart';
import 'package:immich_mobile/domain/services/album_folder_sync.service.dart';
import 'package:immich_mobile/domain/utils/album_hidden_description.dart';
import 'package:immich_mobile/providers/infrastructure/album.provider.dart';
import 'package:immich_mobile/providers/infrastructure/db.provider.dart';
import 'package:immich_mobile/providers/infrastructure/folder_album.provider.dart';
import 'package:immich_mobile/providers/user.provider.dart';

final albumFolderSyncServiceProvider = Provider<AlbumFolderSyncService>((ref) {
  return AlbumFolderSyncService(
    ref.watch(remoteAlbumServiceProvider),
    ref.watch(driftProvider).localAlbumRepository,
    ref.watch(folderAlbumServiceProvider),
    () => ref.read(currentUserProvider),
  );
});

final albumHiddenOptionsProvider = Provider<Map<String, AlbumHiddenOptions>>((ref) {
  final albums = ref.watch(remoteAlbumProvider.select((state) => state.albums));
  return {for (final album in albums) album.id: AlbumHiddenDescription.parse(album.description)};
});

final albumHasSyncProvider = Provider.family<bool, String>((ref, albumId) {
  return ref.watch(albumHiddenOptionsProvider)[albumId]?.hasSync ?? false;
});

final albumHasAutoProvider = Provider.family<bool, String>((ref, albumId) {
  final options = ref.watch(albumHiddenOptionsProvider)[albumId];
  if (options?.hasAuto ?? false) {
    return true;
  }
  return false;
});

Future<RemoteAlbum> saveAlbumSyncFolders(WidgetRef ref, RemoteAlbum album, List<String> folderNames) async {
  await ref.read(albumFolderSyncServiceProvider).setSyncFolders(album, folderNames);
  await ref.read(remoteAlbumProvider.notifier).refresh();
  return (await ref.read(remoteAlbumServiceProvider).get(album.id)) ?? album;
}
