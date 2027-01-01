import 'dart:async';

import 'package:auto_route/auto_route.dart';
import 'package:flutter/material.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:immich_mobile/domain/filename_date/filename_date_pattern.dart';
import 'package:immich_mobile/domain/models/asset/base_asset.model.dart';
import 'package:immich_mobile/domain/models/timeline.model.dart';
import 'package:immich_mobile/domain/services/timeline.service.dart';
import 'package:immich_mobile/presentation/widgets/asset_viewer/asset_viewer.page.dart';
import 'package:immich_mobile/presentation/widgets/timeline/timeline.widget.dart';
import 'package:immich_mobile/providers/infrastructure/filename_date_repair.provider.dart';
import 'package:immich_mobile/providers/infrastructure/timeline.provider.dart';
import 'package:immich_mobile/providers/timeline/multiselect.provider.dart';
import 'package:immich_mobile/routing/router.dart';

class FilenameDatePhotoGrid extends ConsumerStatefulWidget {
  const FilenameDatePhotoGrid({
    super.key,
    required this.assets,
    this.groupDates = const {},
    this.onSelectionChanged,
  });

  final List<FilenameDateAsset> assets;
  final Map<String, DateTime> groupDates;
  final ValueChanged<List<BaseAsset>>? onSelectionChanged;

  @override
  ConsumerState<FilenameDatePhotoGrid> createState() => _FilenameDatePhotoGridState();
}

class _FilenameDatePhotoGridState extends ConsumerState<FilenameDatePhotoGrid> {
  List<BaseAsset> _preview = const [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  @override
  void didUpdateWidget(covariant FilenameDatePhotoGrid oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_sameKeys(oldWidget.assets, widget.assets)) {
      unawaited(_load());
    }
  }

  bool _sameKeys(List<FilenameDateAsset> left, List<FilenameDateAsset> right) {
    if (left.length != right.length) {
      return false;
    }
    for (var i = 0; i < left.length; i++) {
      if (left[i].key != right[i].key) {
        return false;
      }
    }
    return true;
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final preview = await ref.read(filenameDateRepairServiceProvider).loadPreviewAssets(widget.assets);
    if (!mounted) {
      return;
    }
    setState(() {
      _preview = preview;
      _loading = false;
    });
  }

  List<BaseAsset> get _displayAssets {
    if (widget.groupDates.isEmpty) {
      return _preview;
    }
    return [
      for (final asset in _preview)
        _withCreatedAt(asset, widget.groupDates[_previewKey(asset)] ?? asset.createdAt),
    ];
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_preview.isEmpty) {
      return const SizedBox.shrink();
    }

    final displayAssets = _displayAssets;
    return ProviderScope(
      key: ValueKey(displayAssets.map((asset) => '${asset.id}:${asset.createdAt.toIso8601String()}').join('|')),
      overrides: [
        timelineServiceProvider.overrideWith((ref) {
          final timelineService = ref
              .watch(timelineFactoryProvider)
              .fromAssetsWithBuckets(displayAssets, TimelineOrigin.search);
          ref.onDispose(timelineService.dispose);
          return timelineService;
        }),
      ],
      child: _FilenameDateTimelineBody(onSelectionChanged: widget.onSelectionChanged),
    );
  }
}

class _FilenameDateTimelineBody extends ConsumerStatefulWidget {
  const _FilenameDateTimelineBody({this.onSelectionChanged});

  final ValueChanged<List<BaseAsset>>? onSelectionChanged;

  @override
  ConsumerState<_FilenameDateTimelineBody> createState() => _FilenameDateTimelineBodyState();
}

class _FilenameDateTimelineBodyState extends ConsumerState<_FilenameDateTimelineBody> {
  @override
  Widget build(BuildContext context) {
    ref.listen(multiSelectProvider.select((state) => state.selectedAssets), (_, selected) {
      widget.onSelectionChanged?.call(selected.toList(growable: false));
    });

    return const Timeline(
      appBar: null,
      bottomSheet: null,
      groupBy: GroupAssetsBy.day,
      withScrubber: true,
    );
  }
}

Future<void> openFilenameDateAssetViewer({
  required BuildContext context,
  required WidgetRef ref,
  required List<FilenameDateAsset> assets,
  required String assetKey,
}) async {
  final preview = await ref.read(filenameDateRepairServiceProvider).loadPreviewAssets(assets);
  if (!context.mounted || preview.isEmpty) {
    return;
  }

  final index = preview.indexWhere((asset) => _previewKey(asset) == assetKey);
  if (index < 0) {
    return;
  }

  final timeline = ref.read(timelineFactoryProvider).fromAssets(preview, TimelineOrigin.search);
  try {
    for (var i = 0; i < 50 && timeline.totalAssets == 0; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    await timeline.loadAssets(index, 1);
    if (!context.mounted) {
      return;
    }
    AssetViewer.setAsset(ref, preview[index]);
    await context.pushRoute(AssetViewerRoute(initialIndex: index, timelineService: timeline));
  } finally {
    await timeline.dispose();
  }
}

String filenameDatePreviewKey(BaseAsset asset) => _previewKey(asset);

String _previewKey(BaseAsset asset) {
  return switch (asset) {
    RemoteAsset(:final id) => 'remote:$id',
    LocalAsset(:final id) => 'local:$id',
  };
}

BaseAsset _withCreatedAt(BaseAsset asset, DateTime createdAt) {
  return switch (asset) {
    RemoteAsset() => asset.copyWith(createdAt: createdAt),
    LocalAsset() => asset.copyWith(createdAt: createdAt),
  };
}
