import 'package:immich_mobile/domain/models/asset/base_asset.model.dart';
import 'package:immich_mobile/domain/services/timeline.service.dart';

const kTimelineAssetPageSize = 256;

Future<List<BaseAsset>> loadTimelineQueryAssets(
  TimelineQuery query, {
  int pageSize = kTimelineAssetPageSize,
}) async {
  final assets = <BaseAsset>[];
  var offset = 0;

  while (true) {
    final page = await query.assetSource(offset, pageSize);
    assets.addAll(page);
    if (page.length < pageSize) {
      return assets;
    }
    offset += pageSize;
  }
}
