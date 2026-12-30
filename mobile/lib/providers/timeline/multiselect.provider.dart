// ignore_for_file: use-ref-and-state-synchronously

import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:immich_mobile/domain/models/asset/base_asset.model.dart';
import 'package:immich_mobile/domain/services/timeline.service.dart';
import 'package:immich_mobile/providers/infrastructure/timeline.provider.dart';

part 'multiselect.provider.freezed.dart';

final multiSelectProvider = NotifierProvider<MultiSelectNotifier, MultiSelectState>(
  MultiSelectNotifier.new,
  dependencies: [timelineServiceProvider],
);

@freezed
abstract class MultiSelectState with _$MultiSelectState {
  const MultiSelectState._();

  const factory MultiSelectState({
    required Set<BaseAsset> selectedAssets,
    required Set<BaseAsset> lockedSelectionAssets,
    @Default(false) bool forceEnable,
  }) = _MultiSelectState;

  bool get isEnabled => selectedAssets.isNotEmpty;

  /// Cloud only
  bool get hasRemote =>
      selectedAssets.any((asset) => asset.storage == AssetState.remote || asset.storage == AssetState.merged);

  // ignore: unused-code
  bool get hasMerged => selectedAssets.any((asset) => asset.storage == AssetState.merged);
  // ignore: unused-code
  bool get onlyLocal => selectedAssets.any((asset) => asset.storage == AssetState.local);
  // ignore: unused-code
  bool get onlyRemote => selectedAssets.any((asset) => asset.storage == AssetState.remote);
}

class MultiSelectNotifier extends Notifier<MultiSelectState> {
  MultiSelectNotifier([this._defaultState]);
  final MultiSelectState? _defaultState;

  TimelineService get _timelineService => ref.read(timelineServiceProvider);

  @override
  MultiSelectState build() {
    return _defaultState ?? const MultiSelectState(selectedAssets: {}, lockedSelectionAssets: {}, forceEnable: false);
  }

  void selectAsset(BaseAsset asset) {
    if (state.selectedAssets.contains(asset)) {
      return;
    }

    state = state.copyWith(selectedAssets: {...state.selectedAssets, asset});
  }

  void deselectAsset(BaseAsset asset) {
    if (!state.selectedAssets.contains(asset)) {
      return;
    }

    state = state.copyWith(selectedAssets: state.selectedAssets.where((a) => a != asset).toSet());
  }

  void toggleAssetSelection(BaseAsset asset) {
    if (state.selectedAssets.contains(asset)) {
      deselectAsset(asset);
    } else {
      selectAsset(asset);
    }
  }

  void reset() {
    state = const MultiSelectState(selectedAssets: {}, lockedSelectionAssets: {}, forceEnable: false);
  }

  bool _isLocked(BaseAsset asset) => state.lockedSelectionAssets.any((locked) => locked == asset);

  List<BaseAsset> _selectableAssets(List<BaseAsset> assets) =>
      assets.where((asset) => !_isLocked(asset)).toList(growable: false);

  bool areAllSelected(List<BaseAsset> assets) {
    final selectable = _selectableAssets(assets);
    return selectable.isNotEmpty && selectable.every(state.selectedAssets.contains);
  }

  Future<void> selectAll([List<BaseAsset>? assets]) async {
    final viewAssets = assets ?? await _timelineService.loadAllAssets();
    final selectable = _selectableAssets(viewAssets);
    if (selectable.isEmpty) {
      return;
    }

    state = state.copyWith(selectedAssets: {...state.selectedAssets, ...selectable});
  }

  void deselectAll() {
    if (state.selectedAssets.isEmpty) {
      return;
    }

    state = state.copyWith(selectedAssets: {});
  }

  Future<void> toggleSelectAll([List<BaseAsset>? assets]) async {
    final viewAssets = assets ?? await _timelineService.loadAllAssets();
    if (areAllSelected(viewAssets)) {
      final selectable = _selectableAssets(viewAssets);
      final selectedAssets = state.selectedAssets.toSet()..removeAll(selectable);
      state = state.copyWith(selectedAssets: selectedAssets);
      return;
    }

    await selectAll(viewAssets);
  }

  Future<void> toggleBucketSelection(int offset, int bucketCount) async {
    final assets = await _timelineService.loadAssets(offset, bucketCount);
    toggleBucketSelectionByAssets(assets);
  }

  void toggleBucketSelectionByAssets(List<BaseAsset> bucketAssets) {
    if (bucketAssets.isEmpty) {
      return;
    }

    // Check if all assets in this bucket are currently selected
    final allSelected = bucketAssets.every((asset) => state.selectedAssets.contains(asset));

    final selectedAssets = state.selectedAssets.toSet();

    if (allSelected) {
      // If all assets in this bucket are selected, deselect them
      selectedAssets.removeAll(bucketAssets);
    } else {
      // If not all assets in this bucket are selected, select them all
      selectedAssets.addAll(bucketAssets);
    }

    state = state.copyWith(selectedAssets: selectedAssets);
  }
}
