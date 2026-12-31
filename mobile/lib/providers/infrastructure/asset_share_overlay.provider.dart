import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:immich_mobile/domain/models/asset_share_overlay.dart';
import 'package:immich_mobile/providers/infrastructure/album.provider.dart';
import 'package:immich_mobile/providers/infrastructure/remote_album.provider.dart';

final assetShareOverlayProvider = FutureProvider.autoDispose.family<AssetShareOverlay, String>((ref, assetId) async {
  final albums = await ref.watch(albumsContainingAssetProvider(assetId).future);
  if (albums.isEmpty) {
    return AssetShareOverlay.empty;
  }

  // Keep overlay in sync when album membership changes.
  for (final album in albums) {
    await ref.watch(remoteAlbumMembersProvider(album.id).future);
  }

  return ref.read(remoteAlbumServiceProvider).getAssetShareOverlay(assetId);
});
