import 'package:flutter_test/flutter_test.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:immich_mobile/constants/constants.dart';
import 'package:immich_mobile/domain/models/asset/base_asset.model.dart';
import 'package:immich_mobile/domain/models/timeline.model.dart';
import 'package:immich_mobile/domain/services/timeline.service.dart';
import 'package:immich_mobile/providers/infrastructure/timeline.provider.dart';
import 'package:immich_mobile/providers/timeline/multiselect.provider.dart';

import '../factories/remote_asset_factory.dart';

void main() {
  Future<TimelineService> createTimeline(List<BaseAsset> assets) async {
    final service = TimelineService((
      assetSource: (index, count) async => assets.skip(index).take(count).toList(growable: false),
      bucketSource: () => Stream.value([Bucket(assetCount: assets.length)]),
      origin: TimelineOrigin.main,
    ));

    final deadline = DateTime.now().add(const Duration(seconds: 2));
    while (service.totalAssets != assets.length) {
      if (DateTime.now().isAfter(deadline)) {
        fail('Timeline did not finish loading');
      }
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }

    return service;
  }

  List<RemoteAsset> assetsOf(int count) =>
      List.generate(count, (index) => RemoteAssetFactory.create(id: 'asset-$index', name: 'photo_$index.jpg'));

  test('loadAllAssets pages through more than one timeline batch', () async {
    final assets = assetsOf(kTimelineAssetLoadBatchSize + 20);
    final service = await createTimeline(assets);
    addTearDown(service.dispose);

    final loaded = await service.loadAllAssets();

    expect(loaded, hasLength(assets.length));
    expect(loaded.map((asset) => asset.name), assets.map((asset) => asset.name));
    expect(service.getAssets(0, 10), assets.take(10));
  });

  test('selectAll selects every asset in the current timeline view', () async {
    final assets = assetsOf(5);
    final service = await createTimeline(assets);
    addTearDown(service.dispose);

    final container = ProviderContainer(overrides: [timelineServiceProvider.overrideWith((ref) => service)]);
    addTearDown(container.dispose);

    await container.read(multiSelectProvider.notifier).selectAll();

    expect(container.read(multiSelectProvider).selectedAssets, unorderedEquals(assets));
  });

  test('toggleSelectAll deselects the view when every asset is already selected', () async {
    final assets = assetsOf(3);
    final service = await createTimeline(assets);
    addTearDown(service.dispose);

    final container = ProviderContainer(overrides: [timelineServiceProvider.overrideWith((ref) => service)]);
    addTearDown(container.dispose);

    final notifier = container.read(multiSelectProvider.notifier);
    await notifier.selectAll();
    await notifier.toggleSelectAll();

    expect(container.read(multiSelectProvider).selectedAssets, isEmpty);
  });

  test('selectAll skips locked assets in picker mode', () async {
    final assets = assetsOf(3);
    final service = await createTimeline(assets);
    addTearDown(service.dispose);

    final container = ProviderContainer(
      overrides: [
        timelineServiceProvider.overrideWith((ref) => service),
        multiSelectProvider.overrideWith(
          () => MultiSelectNotifier(
            MultiSelectState(selectedAssets: {}, lockedSelectionAssets: {assets.first}, forceEnable: true),
          ),
        ),
      ],
    );
    addTearDown(container.dispose);

    await container.read(multiSelectProvider.notifier).selectAll();

    expect(container.read(multiSelectProvider).selectedAssets, unorderedEquals(assets.skip(1)));
    expect(container.read(multiSelectProvider).forceEnable, isTrue);
  });
}
