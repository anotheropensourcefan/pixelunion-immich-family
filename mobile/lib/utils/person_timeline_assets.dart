import 'package:immich_mobile/domain/models/asset/base_asset.model.dart';
import 'package:immich_mobile/domain/models/timeline.model.dart';
import 'package:immich_mobile/infrastructure/repositories/timeline.repository.dart';

const kPersonTimelineAssetPageSize = 256;

/// Loads every remote asset for [personId] that [userId] can see.
///
/// Uses the same Drift person query as the person timeline. This does not go
/// through TimelineService, whose `loadAllAssets()` returns an empty list
/// until timeline buckets have been applied.
Future<List<BaseAsset>> loadPersonTimelineAssets(
  TimelineRepository repository, {
  required String userId,
  required String personId,
  int pageSize = kPersonTimelineAssetPageSize,
}) async {
  final query = repository.person(userId, personId, GroupAssetsBy.none);
  final assets = <BaseAsset>[];
  var offset = 0;

  while (true) {
    final page = await query.assetSource(offset, pageSize);
    assets.addAll(page.where((asset) => asset.remoteId != null && asset.remoteId!.isNotEmpty));
    if (page.length < pageSize) {
      return assets;
    }
    offset += pageSize;
  }
}
