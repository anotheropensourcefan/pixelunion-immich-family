import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:immich_mobile/domain/services/companion_album.service.dart';
import 'package:immich_mobile/infrastructure/repositories/settings.repository.dart';
import 'package:immich_mobile/providers/infrastructure/album.provider.dart';
import 'package:immich_mobile/providers/infrastructure/db.provider.dart';
import 'package:immich_mobile/providers/user.provider.dart';

export 'package:immich_mobile/providers/infrastructure/album.provider.dart' show companionAlbumIndexProvider;

final companionAlbumServiceProvider = Provider<CompanionAlbumService>((ref) {
  final albumService = ref.watch(remoteAlbumServiceProvider);
  final companionService = CompanionAlbumService(
    albumService,
    ref.watch(driftProvider).remoteAlbumRepository,
    SettingsRepository.instance,
    () => ref.read(currentUserProvider),
  );
  albumService.onAssetsChanged = companionService.syncParentIfPresent;
  return companionService;
});
