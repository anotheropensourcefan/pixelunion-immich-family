class AutoAlbumSyncPlan {
  final Set<String> toAdd;
  final Set<String> toRemove;

  const AutoAlbumSyncPlan({required this.toAdd, required this.toRemove});
}

/// Computes album membership changes from a saved Search and local extras.
///
/// Matches that the user excluded by hand stay out. When [keepManualAdds] is on,
/// photos this client did not auto-add, or that are in [manualAddIds], stay even
/// if they no longer match.
AutoAlbumSyncPlan planAutoAlbumMembership({
  required Set<String> matchIds,
  required Set<String> albumAssetIds,
  required bool keepManualAdds,
  required Set<String> manualAddIds,
  required Set<String> manualExcludeIds,
  required Set<String> autoAddedIds,
}) {
  final toAdd = matchIds.difference(albumAssetIds).difference(manualExcludeIds);
  final toRemove = <String>{};

  for (final id in albumAssetIds) {
    if (matchIds.contains(id)) {
      continue;
    }
    final keepAsManual = keepManualAdds && (manualAddIds.contains(id) || !autoAddedIds.contains(id));
    if (keepAsManual) {
      continue;
    }
    toRemove.add(id);
  }

  return AutoAlbumSyncPlan(toAdd: toAdd, toRemove: toRemove);
}

AutoAlbumRecordManualAdd recordManualAlbumAdd({
  required Set<String> addedIds,
  required bool keepManualAdds,
  required Set<String> manualAddIds,
  required Set<String> manualExcludeIds,
  required Set<String> autoAddedIds,
}) {
  return AutoAlbumRecordManualAdd(
    manualAddIds: keepManualAdds ? {...manualAddIds, ...addedIds} : manualAddIds,
    manualExcludeIds: manualExcludeIds.difference(addedIds),
    autoAddedIds: autoAddedIds.difference(addedIds),
  );
}

class AutoAlbumRecordManualAdd {
  final Set<String> manualAddIds;
  final Set<String> manualExcludeIds;
  final Set<String> autoAddedIds;

  const AutoAlbumRecordManualAdd({
    required this.manualAddIds,
    required this.manualExcludeIds,
    required this.autoAddedIds,
  });
}

AutoAlbumRecordManualRemove recordManualAlbumRemove({
  required Set<String> removedIds,
  required Set<String> lastMatchIds,
  required Set<String> manualAddIds,
  required Set<String> manualExcludeIds,
  required Set<String> autoAddedIds,
}) {
  final stillMatching = removedIds.intersection(lastMatchIds);
  return AutoAlbumRecordManualRemove(
    manualAddIds: manualAddIds.difference(removedIds),
    manualExcludeIds: {...manualExcludeIds, ...stillMatching},
    autoAddedIds: autoAddedIds.difference(removedIds),
  );
}

class AutoAlbumRecordManualRemove {
  final Set<String> manualAddIds;
  final Set<String> manualExcludeIds;
  final Set<String> autoAddedIds;

  const AutoAlbumRecordManualRemove({
    required this.manualAddIds,
    required this.manualExcludeIds,
    required this.autoAddedIds,
  });
}
