import 'package:flutter_test/flutter_test.dart';
import 'package:immich_mobile/utils/auto_album_membership.dart';

void main() {
  test('adds matches that are not already in the album or excluded by hand', () {
    final plan = planAutoAlbumMembership(
      matchIds: {'a', 'b', 'c'},
      albumAssetIds: {'a'},
      keepManualAdds: false,
      manualAddIds: {},
      manualExcludeIds: {'c'},
      autoAddedIds: {'a'},
    );

    expect(plan.toAdd, {'b'});
    expect(plan.toRemove, isEmpty);
  });

  test('removes photos that no longer match when manual extras are off', () {
    final plan = planAutoAlbumMembership(
      matchIds: {'a'},
      albumAssetIds: {'a', 'extra'},
      keepManualAdds: false,
      manualAddIds: {'extra'},
      manualExcludeIds: {},
      autoAddedIds: {'a'},
    );

    expect(plan.toAdd, isEmpty);
    expect(plan.toRemove, {'extra'});
  });

  test('keeps manual extras when the option is on', () {
    final plan = planAutoAlbumMembership(
      matchIds: {'a'},
      albumAssetIds: {'a', 'manual', 'from-editor'},
      keepManualAdds: true,
      manualAddIds: {'manual'},
      manualExcludeIds: {},
      autoAddedIds: {'a'},
    );

    expect(plan.toRemove, isEmpty);
  });

  test('still removes auto-added photos that stop matching when extras are on', () {
    final plan = planAutoAlbumMembership(
      matchIds: {'a'},
      albumAssetIds: {'a', 'stale-auto'},
      keepManualAdds: true,
      manualAddIds: {},
      manualExcludeIds: {},
      autoAddedIds: {'a', 'stale-auto'},
    );

    expect(plan.toRemove, {'stale-auto'});
  });

  test('records a manual exclude when a still-matching photo is removed', () {
    final updated = recordManualAlbumRemove(
      removedIds: {'match', 'extra'},
      lastMatchIds: {'match'},
      manualAddIds: {'extra'},
      manualExcludeIds: {},
      autoAddedIds: {'match'},
    );

    expect(updated.manualExcludeIds, {'match'});
    expect(updated.manualAddIds, isEmpty);
    expect(updated.autoAddedIds, isEmpty);
  });

  test('clears a manual exclude when the photo is added again', () {
    final updated = recordManualAlbumAdd(
      addedIds: {'match'},
      keepManualAdds: true,
      manualAddIds: {},
      manualExcludeIds: {'match'},
      autoAddedIds: {},
    );

    expect(updated.manualExcludeIds, isEmpty);
    expect(updated.manualAddIds, {'match'});
  });
}
