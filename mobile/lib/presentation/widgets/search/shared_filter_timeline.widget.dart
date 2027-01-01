import 'dart:async';

import 'package:flutter/material.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:immich_mobile/domain/models/asset/base_asset.model.dart';
import 'package:immich_mobile/domain/models/timeline.model.dart';
import 'package:immich_mobile/domain/services/timeline.service.dart';
import 'package:immich_mobile/infrastructure/repositories/local_search_filter.repository.dart';
import 'package:immich_mobile/models/search/search_filter.model.dart';
import 'package:immich_mobile/models/search/view_search_filter.dart';
import 'package:immich_mobile/presentation/widgets/search/search_filter_bar.widget.dart';
import 'package:immich_mobile/presentation/widgets/bottom_sheet/general_bottom_sheet.widget.dart';
import 'package:immich_mobile/presentation/widgets/timeline/timeline.widget.dart';
import 'package:immich_mobile/widgets/common/immich_sliver_app_bar.dart';
import 'package:immich_mobile/providers/infrastructure/db.provider.dart';
import 'package:immich_mobile/providers/infrastructure/search.provider.dart';
import 'package:immich_mobile/providers/infrastructure/timeline.provider.dart';
import 'package:immich_mobile/providers/user.provider.dart';
import 'package:sliver_tools/sliver_tools.dart';

class SharedFilterTimeline extends ConsumerStatefulWidget {
  const SharedFilterTimeline({
    super.key,
    required this.preset,
    required this.origin,
    required this.createDefaultTimeline,
    required this.loadViewAssets,
    this.appBar = const ImmichSliverAppBar(floating: true, pinned: false, snap: false),
    this.bottomSheet = const GeneralBottomSheet(minChildSize: 0.23),
    this.leadingTopSliver,
    this.groupBy,
  });

  final SearchFilter preset;
  final TimelineOrigin origin;
  final TimelineService Function(WidgetRef ref) createDefaultTimeline;
  final Future<List<BaseAsset>> Function(WidgetRef ref) loadViewAssets;
  final Widget? appBar;
  final Widget? bottomSheet;
  final Widget? leadingTopSliver;
  final GroupAssetsBy? groupBy;

  @override
  ConsumerState<SharedFilterTimeline> createState() => _SharedFilterTimelineState();
}

class _SharedFilterTimelineState extends ConsumerState<SharedFilterTimeline> {
  late SearchFilter _filter;
  List<BaseAsset>? _filteredAssets;
  bool _loading = false;
  int _requestId = 0;

  @override
  void initState() {
    super.initState();
    _filter = widget.preset.syncedDisplay();
  }

  @override
  void didUpdateWidget(covariant SharedFilterTimeline oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.preset != widget.preset && !viewFilterHasExtras(_filter, oldWidget.preset)) {
      _filter = widget.preset.syncedDisplay();
      _filteredAssets = null;
    }
  }

  Future<void> _onFilterChanged(SearchFilter next) async {
    final requestId = ++_requestId;
    setState(() {
      _filter = next.syncedDisplay();
    });

    if (!viewFilterHasExtras(_filter, widget.preset.syncedDisplay())) {
      setState(() {
        _filteredAssets = null;
        _loading = false;
      });
      return;
    }

    setState(() => _loading = true);
    try {
      final assets = await widget.loadViewAssets(ref);
      final effective = await _resolveAccess(_filter);
      var matched = await LocalSearchFilterRepository(ref.read(driftProvider)).filterAssets(assets, effective);
      if (_needsRemoteTagSearch(effective)) {
        matched = await _intersectRemoteSearch(matched, effective);
      }
      if (!mounted || requestId != _requestId) {
        return;
      }
      setState(() {
        _filteredAssets = matched;
        _loading = false;
      });
    } catch (_) {
      if (!mounted || requestId != _requestId) {
        return;
      }
      setState(() {
        _filteredAssets = const [];
        _loading = false;
      });
    }
  }

  bool _needsRemoteTagSearch(SearchFilter filter) {
    return (filter.tags?.isNotEmpty ?? false) ||
        (filter.ocr != null && filter.ocr!.isNotEmpty) ||
        (filter.context != null && filter.context!.isNotEmpty);
  }

  Future<List<BaseAsset>> _intersectRemoteSearch(List<BaseAsset> local, SearchFilter filter) async {
    final ids = {for (final asset in local) asset.remoteId};
    final matched = <BaseAsset>[];
    var page = '';
    while (true) {
      final result = await ref.read(searchServiceProvider).search(filter, page);
      if (result == null) {
        break;
      }
      matched.addAll(result.assets.where((asset) => ids.contains(asset.remoteId)));
      if (result.nextPage == null || result.nextPage!.isEmpty) {
        break;
      }
      page = result.nextPage!;
    }
    return matched;
  }

  Future<SearchFilter> _resolveAccess(SearchFilter filter) async {
    if (!filter.hasAlbumAccessFilter) {
      return filter;
    }
    final userId = ref.read(currentUserProvider)?.id;
    if (userId == null) {
      return filter;
    }
    final albums = ref.read(driftProvider).remoteAlbumRepository;
    List<String>? included;
    final excluded = <String>{};

    if (filter.hasSharedWithFilter) {
      final ids = await albums.getAlbumIdsForSearchAccess(
        currentUserId: userId,
        sharedWithMe: filter.sharedWithMe,
        sharedWithUserId: filter.sharedWithUserId,
      );
      if (filter.sharedWithMode == SearchMatchMode.exclude) {
        excluded.addAll(ids);
      } else {
        included = ids;
      }
    }
    if (filter.hasIAmFilter) {
      final ids = await albums.getAlbumIdsForSearchAccess(
        currentUserId: userId,
        sharedWithMe: false,
        iAmRole: filter.iAmRole,
      );
      if (filter.iAmMode == SearchMatchMode.exclude) {
        excluded.addAll(ids);
      } else if (included == null) {
        included = ids;
      } else {
        included = included.toSet().intersection(ids.toSet()).toList();
      }
    }

    return filter.copyWith(
      resolvedAccessAlbumIds: included ?? const <String>[],
      resolvedExcludedAccessAlbumIds: excluded.toList(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final filterBar = SearchFilterBar(filter: _filter, onChanged: (next) => unawaited(_onFilterChanged(next)));
    final top = widget.leadingTopSliver == null
        ? SliverToBoxAdapter(child: Padding(padding: const EdgeInsets.only(top: 8), child: filterBar))
        : MultiSliver(
            children: [
              widget.leadingTopSliver!,
              SliverToBoxAdapter(child: Padding(padding: const EdgeInsets.only(top: 8, bottom: 4), child: filterBar)),
            ],
          );

    return ProviderScope(
      overrides: [
        timelineServiceProvider.overrideWith((providerRef) {
          final timelineService = _filteredAssets == null
              ? widget.createDefaultTimeline(ref)
              : providerRef.watch(timelineFactoryProvider).fromAssetsWithBuckets(_filteredAssets!, widget.origin);
          providerRef.onDispose(timelineService.dispose);
          return timelineService;
        }),
      ],
      child: Timeline(
        topSliverWidget: top,
        appBar: widget.appBar,
        bottomSheet: widget.bottomSheet,
        groupBy: widget.groupBy,
        loadingWidget: _loading ? const Center(child: CircularProgressIndicator()) : null,
      ),
    );
  }
}
