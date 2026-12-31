import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:immich_mobile/data/store.dart';
import 'package:immich_mobile/domain/models/asset/base_asset.model.dart';
import 'package:immich_mobile/domain/services/search.service.dart';
import 'package:immich_mobile/infrastructure/repositories/search_api.repository.dart';
import 'package:immich_mobile/providers/api.provider.dart';
import 'package:immich_mobile/providers/infrastructure/db.provider.dart';
import 'package:immich_mobile/providers/user.provider.dart';

final searchApiRepositoryProvider = Provider(
  (ref) => SearchApiRepository(
    ref.watch(apiServiceProvider).searchApi,
    loadPersonIds: () async {
      final people = await ref.read(Store.people.all().future);
      return people.map((person) => person.id).toList();
    },
  ),
);

final searchServiceProvider = Provider((ref) {
  final albums = ref.watch(driftProvider).remoteAlbumRepository;
  return SearchService(
    ref.watch(searchApiRepositoryProvider),
    currentUserId: () => ref.read(currentUserProvider)?.id,
    loadAccessAlbumIds: ({required currentUserId, required sharedWithMe, sharedWithUserId, iAmRole}) {
      return albums.getAlbumIdsForSearchAccess(
        currentUserId: currentUserId,
        sharedWithMe: sharedWithMe,
        sharedWithUserId: sharedWithUserId,
        iAmRole: iAmRole,
      );
    },
    loadAccessAssets: (albumIds, {required archive}) async {
      final assets = await albums.getAssetsForSearchAccess(
        albumIds: albumIds,
        visibility: archive ? AssetVisibility.archive : AssetVisibility.timeline,
      );
      return assets;
    },
  );
});
