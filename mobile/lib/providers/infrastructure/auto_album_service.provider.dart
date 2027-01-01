import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:immich_mobile/data/server/tag.dart';
import 'package:immich_mobile/domain/services/auto_album.service.dart';
import 'package:immich_mobile/infrastructure/repositories/auto_album.repository.dart';
import 'package:immich_mobile/providers/infrastructure/album.provider.dart';
import 'package:immich_mobile/providers/infrastructure/db.provider.dart';
import 'package:immich_mobile/providers/infrastructure/search.provider.dart';

final autoAlbumPersistenceProvider = Provider<AutoAlbumPersistence>((ref) => const StoreAutoAlbumPersistence());

final autoAlbumServiceProvider = Provider<AutoAlbumService>(
  (ref) => AutoAlbumService(
    ref.watch(searchServiceProvider),
    ref.watch(remoteAlbumServiceProvider),
    ref.watch(autoAlbumPersistenceProvider),
    loadPeople: () => ref.read(driftProvider).peopleDatabaseRepository.getVisibleNamed(),
    loadTags: () => ref.read(tagApiRepositoryProvider).getAll(),
  ),
);
