import 'dart:async';

import 'package:flutter/material.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:immich_mobile/domain/models/asset/base_asset.model.dart';
import 'package:immich_mobile/domain/services/timeline.service.dart';
import 'package:immich_mobile/extensions/build_context_extensions.dart';
import 'package:immich_mobile/generated/translations.g.dart';
import 'package:immich_mobile/presentation/pages/search/paginated_search.provider.dart';
import 'package:immich_mobile/providers/haptic_feedback.provider.dart';
import 'package:immich_mobile/providers/infrastructure/readonly_mode.provider.dart';
import 'package:immich_mobile/providers/infrastructure/timeline.provider.dart';
import 'package:immich_mobile/providers/timeline/multiselect.provider.dart';

class SelectAllTimelineButton extends ConsumerStatefulWidget {
  final bool compact;

  const SelectAllTimelineButton({super.key, this.compact = false});

  @override
  ConsumerState<SelectAllTimelineButton> createState() => _SelectAllTimelineButtonState();
}

class _SelectAllTimelineButtonState extends ConsumerState<SelectAllTimelineButton> {
  bool _busy = false;

  Future<List<BaseAsset>> _currentViewAssets() async {
    final timeline = ref.read(timelineServiceProvider);
    if (timeline.origin == TimelineOrigin.search) {
      await ref.read(paginatedSearchProvider.notifier).loadAllRemaining();
      return ref.read(paginatedSearchProvider).assets;
    }

    return timeline.loadAllAssets();
  }

  Future<void> _toggleSelectAll() async {
    if (_busy) {
      return;
    }

    setState(() => _busy = true);
    try {
      final assets = await _currentViewAssets();
      if (!mounted) {
        return;
      }
      await ref.read(multiSelectProvider.notifier).toggleSelectAll(assets);
      ref.read(hapticFeedbackProvider.notifier).heavyImpact();
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isReadonlyModeEnabled = ref.watch(readonlyModeProvider);
    if (isReadonlyModeEnabled) {
      return const SizedBox.shrink();
    }

    final timeline = ref.watch(timelineServiceProvider);
    final isSearchView = timeline.origin == TimelineOrigin.search;
    final searchAssets = isSearchView
        ? ref.watch(paginatedSearchProvider.select((state) => state.assets))
        : const <BaseAsset>[];
    final searchHasMore = isSearchView && ref.watch(paginatedSearchProvider.select((state) => state.nextPage != null));
    final viewCount = isSearchView ? searchAssets.length : timeline.totalAssets;
    if (viewCount <= 0) {
      return const SizedBox.shrink();
    }

    final selectedCount = ref.watch(multiSelectProvider.select((state) => state.selectedAssets.length));
    final lockedCount = ref.watch(multiSelectProvider.select((state) => state.lockedSelectionAssets.length));
    final selectableCount = viewCount > lockedCount ? viewCount - lockedCount : 0;
    final allSelected = !searchHasMore && selectableCount > 0 && selectedCount >= selectableCount;
    final label = allSelected ? context.t.deselect_all : context.t.select_all;

    if (widget.compact) {
      return TextButton(
        onPressed: _busy ? null : () => unawaited(_toggleSelectAll()),
        child: _busy
            ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
            : Text(label, style: context.textTheme.titleSmall?.copyWith(color: context.colorScheme.primary)),
      );
    }

    return ElevatedButton.icon(
      onPressed: _busy ? null : () => unawaited(_toggleSelectAll()),
      icon: _busy
          ? SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(strokeWidth: 2, color: context.colorScheme.onPrimary),
            )
          : Icon(allSelected ? Icons.deselect : Icons.select_all, color: context.colorScheme.onPrimary),
      label: Text(label, style: context.textTheme.titleSmall?.copyWith(color: context.colorScheme.onPrimary)),
    );
  }
}
