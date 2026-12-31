import 'package:flutter_test/flutter_test.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:immich_mobile/domain/models/asset/base_asset.model.dart';
import 'package:immich_mobile/domain/models/timeline.model.dart';
import 'package:immich_mobile/domain/services/timeline.service.dart';
import 'package:immich_mobile/providers/infrastructure/timeline.provider.dart';
import 'package:immich_mobile/providers/timeline/multiselect.provider.dart';

import '../factories/remote_asset_factory.dart';

void main() {
  Future<TimelineService> createFolderTimeline(List<BaseAsset> assets) async {
    final service = TimelineService((
      assetSource: (index, count) async => assets.skip(index).take(count).toList(growable: false),
      bucketSource: () => Stream.value([Bucket(assetCount: assets.length)]),
      origin: TimelineOrigin.folder,
    ));

    final deadline = DateTime.now().add(const Duration(seconds: 2));
    while (service.totalAssets != assets.length) {
      if (DateTime.now().isAfter(deadline)) {
        fail('Folder timeline did not finish loading');
      }
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }

    return service;
  }

  test('selectAll selects every photo in the current folder view', () async {
    final assets = List.generate(4, (index) => RemoteAssetFactory.create(id: 'folder-$index'));
    final service = await createFolderTimeline(assets);
    addTearDown(service.dispose);

    final container = ProviderContainer(overrides: [timelineServiceProvider.overrideWith((ref) => service)]);
    addTearDown(container.dispose);

    await container.read(multiSelectProvider.notifier).selectAll(assets);

    expect(container.read(multiSelectProvider).selectedAssets, unorderedEquals(assets));
  });

  test('toggleSelectAll clears the folder selection when every photo is selected', () async {
    final assets = List.generate(3, (index) => RemoteAssetFactory.create(id: 'folder-$index'));
    final service = await createFolderTimeline(assets);
    addTearDown(service.dispose);

    final container = ProviderContainer(overrides: [timelineServiceProvider.overrideWith((ref) => service)]);
    addTearDown(container.dispose);

    final notifier = container.read(multiSelectProvider.notifier);
    await notifier.toggleSelectAll(assets);
    await notifier.toggleSelectAll(assets);

    expect(container.read(multiSelectProvider).selectedAssets, isEmpty);
  });
}
