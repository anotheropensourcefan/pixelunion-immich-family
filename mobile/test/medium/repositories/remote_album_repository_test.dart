import 'package:flutter_test/flutter_test.dart';
import 'package:immich_mobile/constants/enums.dart';
import 'package:immich_mobile/domain/models/album/album.model.dart';
import 'package:immich_mobile/domain/models/asset_share_overlay.dart';
import 'package:immich_mobile/infrastructure/repositories/remote_album.repository.dart';

import '../repository_context.dart';

void main() {
  late MediumRepositoryContext ctx;
  late RemoteAlbumRepository sut;

  setUp(() async {
    ctx = MediumRepositoryContext();
    sut = RemoteAlbumRepository(ctx.db);
  });

  tearDown(() async {
    await ctx.dispose();
  });

  group('addAssets', () {
    test('sets the first added asset as thumbnail when the album has no thumbnail', () async {
      final user = await ctx.newUser();
      final album = await ctx.newRemoteAlbum(ownerId: user.id);
      final asset = await ctx.newRemoteAsset(ownerId: user.id);

      await sut.addAssets(album.id, [asset.id]);

      final updated = await sut.get(album.id);
      expect(updated?.thumbnailAssetId, asset.id);
      expect(updated?.assetCount, 1);
    });

    test('preserves an existing thumbnail when adding assets', () async {
      final user = await ctx.newUser();
      final thumbnail = await ctx.newRemoteAsset(ownerId: user.id);
      final album = await ctx.newRemoteAlbum(ownerId: user.id, thumbnailAssetId: thumbnail.id);
      final asset = await ctx.newRemoteAsset(ownerId: user.id);

      await sut.addAssets(album.id, [asset.id]);

      final updated = await sut.get(album.id);
      expect(updated?.thumbnailAssetId, thumbnail.id);
      expect(updated?.assetCount, 1);
    });
  });

  group('getAll', () {
    test('returns album when all of its assets are trashed', () async {
      final user = await ctx.newUser();
      final album = await ctx.newRemoteAlbum(ownerId: user.id);
      final asset1 = await ctx.newRemoteAsset(ownerId: user.id, deletedAt: DateTime(2025, 1, 1));
      final asset2 = await ctx.newRemoteAsset(ownerId: user.id, deletedAt: DateTime(2025, 1, 1));
      await ctx.newRemoteAlbumAsset(albumId: album.id, assetId: asset1.id);
      await ctx.newRemoteAlbumAsset(albumId: album.id, assetId: asset2.id);

      final albums = await sut.getAll();

      expect(albums, hasLength(1));
      expect(albums.first.id, album.id);
      expect(albums.first.assetCount, 0);
    });

    test('excludes trashed assets from assetCount', () async {
      final user = await ctx.newUser();
      final album = await ctx.newRemoteAlbum(ownerId: user.id);
      final active1 = await ctx.newRemoteAsset(ownerId: user.id);
      final active2 = await ctx.newRemoteAsset(ownerId: user.id);
      final trashed = await ctx.newRemoteAsset(ownerId: user.id, deletedAt: DateTime(2025, 1, 1));
      await ctx.newRemoteAlbumAsset(albumId: album.id, assetId: active1.id);
      await ctx.newRemoteAlbumAsset(albumId: album.id, assetId: active2.id);
      await ctx.newRemoteAlbumAsset(albumId: album.id, assetId: trashed.id);

      final albums = await sut.getAll();

      expect(albums, hasLength(1));
      expect(albums.first.assetCount, 2);
    });

    test('returns album without assets', () async {
      final user = await ctx.newUser();
      final album = await ctx.newRemoteAlbum(ownerId: user.id);

      final albums = await sut.getAll();

      expect(albums, hasLength(1));
      expect(albums.first.id, album.id);
      expect(albums.first.assetCount, 0);
    });
  });

  group('get', () {
    test('returns the album when all of its assets are trashed', () async {
      final user = await ctx.newUser();
      final album = await ctx.newRemoteAlbum(ownerId: user.id);
      final asset = await ctx.newRemoteAsset(ownerId: user.id, deletedAt: DateTime(2025, 1, 1));
      await ctx.newRemoteAlbumAsset(albumId: album.id, assetId: asset.id);

      final result = await sut.get(album.id);

      expect(result, isNotNull);
      expect(result?.id, album.id);
      expect(result?.assetCount, 0);
    });
  });

  group('getAlbumsContainingAsset', () {
    test('excludes trashed assets from assetCount', () async {
      final user = await ctx.newUser();
      final album = await ctx.newRemoteAlbum(ownerId: user.id);
      final asset = await ctx.newRemoteAsset(ownerId: user.id);
      final trashed = await ctx.newRemoteAsset(ownerId: user.id, deletedAt: DateTime(2025, 1, 1));
      await ctx.newRemoteAlbumAsset(albumId: album.id, assetId: asset.id);
      await ctx.newRemoteAlbumAsset(albumId: album.id, assetId: trashed.id);

      final albums = await sut.getAlbumsContainingAsset(asset.id);

      expect(albums, hasLength(1));
      expect(albums.first.id, album.id);
      expect(albums.first.assetCount, 1);
    });

    test('returns albums for a trashed asset', () async {
      final user = await ctx.newUser();
      final album = await ctx.newRemoteAlbum(ownerId: user.id);
      final trashed = await ctx.newRemoteAsset(ownerId: user.id, deletedAt: DateTime(2025, 1, 1));
      await ctx.newRemoteAlbumAsset(albumId: album.id, assetId: trashed.id);

      final albums = await sut.getAlbumsContainingAsset(trashed.id);

      expect(albums, hasLength(1));
      expect(albums.first.assetCount, 0);
    });
  });

  group('getSortedAlbumIds', () {
    late String userId;

    setUp(() async {
      final user = await ctx.newUser();
      userId = user.id;
    });

    test('returns empty list when albumIds is empty', () async {
      final result = await sut.getSortedAlbumIds([], aggregation: AssetDateAggregation.start);
      expect(result, isEmpty);
    });

    test('returns single album when only one album exists', () async {
      final album = await ctx.newRemoteAlbum(ownerId: userId);
      final asset = await ctx.newRemoteAsset(ownerId: userId, createdAt: DateTime(2024, 1, 1));
      await ctx.newRemoteAlbumAsset(albumId: album.id, assetId: asset.id);

      final result = await sut.getSortedAlbumIds([album.id], aggregation: AssetDateAggregation.start);
      expect(result, [album.id]);
    });

    test('sorts albums by start date (MIN) ascending', () async {
      // Album 1: Assets from Jan 10 to Jan 20 (start: Jan 10)
      final album1 = await ctx.newRemoteAlbum(ownerId: userId);
      final asset1 = await ctx.newRemoteAsset(ownerId: userId, createdAt: DateTime(2024, 1, 10));
      final asset2 = await ctx.newRemoteAsset(ownerId: userId, createdAt: DateTime(2024, 1, 20));
      await ctx.newRemoteAlbumAsset(albumId: album1.id, assetId: asset1.id);
      await ctx.newRemoteAlbumAsset(albumId: album1.id, assetId: asset2.id);

      // Album 2: Assets from Jan 5 to Jan 15 (start: Jan 5)
      final album2 = await ctx.newRemoteAlbum(ownerId: userId);
      final asset3 = await ctx.newRemoteAsset(ownerId: userId, createdAt: DateTime(2024, 1, 5));
      final asset4 = await ctx.newRemoteAsset(ownerId: userId, createdAt: DateTime(2024, 1, 15));
      await ctx.newRemoteAlbumAsset(albumId: album2.id, assetId: asset3.id);
      await ctx.newRemoteAlbumAsset(albumId: album2.id, assetId: asset4.id);

      // Album 3: Assets from Jan 25 to Jan 30 (start: Jan 25)
      final album3 = await ctx.newRemoteAlbum(ownerId: userId);
      final asset5 = await ctx.newRemoteAsset(ownerId: userId, createdAt: DateTime(2024, 1, 25));
      final asset6 = await ctx.newRemoteAsset(ownerId: userId, createdAt: DateTime(2024, 1, 30));
      await ctx.newRemoteAlbumAsset(albumId: album3.id, assetId: asset5.id);
      await ctx.newRemoteAlbumAsset(albumId: album3.id, assetId: asset6.id);

      final result = await sut.getSortedAlbumIds([
        album1.id,
        album2.id,
        album3.id,
      ], aggregation: AssetDateAggregation.start);

      // Expected order: album2 (Jan 5), album1 (Jan 10), album3 (Jan 25)
      expect(result, [album2.id, album1.id, album3.id]);
    });

    test('sorts albums by end date (MAX) ascending', () async {
      // Album 1: Assets from Jan 10 to Jan 20 (end: Jan 20)
      final album1 = await ctx.newRemoteAlbum(ownerId: userId);
      final asset1 = await ctx.newRemoteAsset(ownerId: userId, createdAt: DateTime(2024, 1, 10));
      final asset2 = await ctx.newRemoteAsset(ownerId: userId, createdAt: DateTime(2024, 1, 20));
      await ctx.newRemoteAlbumAsset(albumId: album1.id, assetId: asset1.id);
      await ctx.newRemoteAlbumAsset(albumId: album1.id, assetId: asset2.id);

      // Album 2: Assets from Jan 5 to Jan 15 (end: Jan 15)
      final album2 = await ctx.newRemoteAlbum(ownerId: userId);
      final asset3 = await ctx.newRemoteAsset(ownerId: userId, createdAt: DateTime(2024, 1, 5));
      final asset4 = await ctx.newRemoteAsset(ownerId: userId, createdAt: DateTime(2024, 1, 15));
      await ctx.newRemoteAlbumAsset(albumId: album2.id, assetId: asset3.id);
      await ctx.newRemoteAlbumAsset(albumId: album2.id, assetId: asset4.id);

      // Album 3: Assets from Jan 25 to Jan 30 (end: Jan 30)
      final album3 = await ctx.newRemoteAlbum(ownerId: userId);
      final asset5 = await ctx.newRemoteAsset(ownerId: userId, createdAt: DateTime(2024, 1, 25));
      final asset6 = await ctx.newRemoteAsset(ownerId: userId, createdAt: DateTime(2024, 1, 30));
      await ctx.newRemoteAlbumAsset(albumId: album3.id, assetId: asset5.id);
      await ctx.newRemoteAlbumAsset(albumId: album3.id, assetId: asset6.id);

      final result = await sut.getSortedAlbumIds([
        album1.id,
        album2.id,
        album3.id,
      ], aggregation: AssetDateAggregation.end);

      // Expected order: album2 (Jan 15), album1 (Jan 20), album3 (Jan 30)
      expect(result, [album2.id, album1.id, album3.id]);
    });

    test('handles albums with single asset', () async {
      final album1 = await ctx.newRemoteAlbum(ownerId: userId);
      final asset1 = await ctx.newRemoteAsset(ownerId: userId, createdAt: DateTime(2024, 1, 15));
      await ctx.newRemoteAlbumAsset(albumId: album1.id, assetId: asset1.id);

      final album2 = await ctx.newRemoteAlbum(ownerId: userId);
      final asset2 = await ctx.newRemoteAsset(ownerId: userId, createdAt: DateTime(2024, 1, 10));
      await ctx.newRemoteAlbumAsset(albumId: album2.id, assetId: asset2.id);

      final result = await sut.getSortedAlbumIds([album1.id, album2.id], aggregation: AssetDateAggregation.start);

      expect(result, [album2.id, album1.id]);
    });

    test('only returns requested album IDs in the result', () async {
      // Create 3 albums
      final album1 = await ctx.newRemoteAlbum(ownerId: userId);
      final asset1 = await ctx.newRemoteAsset(ownerId: userId, createdAt: DateTime(2024, 1, 10));
      await ctx.newRemoteAlbumAsset(albumId: album1.id, assetId: asset1.id);

      final album2 = await ctx.newRemoteAlbum(ownerId: userId);
      final asset2 = await ctx.newRemoteAsset(ownerId: userId, createdAt: DateTime(2024, 1, 5));
      await ctx.newRemoteAlbumAsset(albumId: album2.id, assetId: asset2.id);

      final album3 = await ctx.newRemoteAlbum(ownerId: userId);
      final asset3 = await ctx.newRemoteAsset(ownerId: userId, createdAt: DateTime(2024, 1, 15));
      await ctx.newRemoteAlbumAsset(albumId: album3.id, assetId: asset3.id);

      // Only request album1 and album3
      final result = await sut.getSortedAlbumIds([album1.id, album3.id], aggregation: AssetDateAggregation.start);

      // Should only return album1 and album3, not album2
      expect(result, [album1.id, album3.id]);
    });

    test('handles albums with same date correctly', () async {
      final sameDate = DateTime(2024, 1, 10);

      final album1 = await ctx.newRemoteAlbum(ownerId: userId);
      final asset1 = await ctx.newRemoteAsset(ownerId: userId, createdAt: sameDate);
      await ctx.newRemoteAlbumAsset(albumId: album1.id, assetId: asset1.id);

      final album2 = await ctx.newRemoteAlbum(ownerId: userId);
      final asset2 = await ctx.newRemoteAsset(ownerId: userId, createdAt: sameDate);
      await ctx.newRemoteAlbumAsset(albumId: album2.id, assetId: asset2.id);

      final result = await sut.getSortedAlbumIds([album1.id, album2.id], aggregation: AssetDateAggregation.start);

      // Both albums have the same date, so both should be returned
      expect(result, hasLength(2));
      expect(result, containsAll([album1.id, album2.id]));
    });

    test('handles albums across different years', () async {
      final album1 = await ctx.newRemoteAlbum(ownerId: userId);
      final asset1 = await ctx.newRemoteAsset(ownerId: userId, createdAt: DateTime(2023, 12, 25));
      await ctx.newRemoteAlbumAsset(albumId: album1.id, assetId: asset1.id);

      final album2 = await ctx.newRemoteAlbum(ownerId: userId);
      final asset2 = await ctx.newRemoteAsset(ownerId: userId, createdAt: DateTime(2024, 1, 5));
      await ctx.newRemoteAlbumAsset(albumId: album2.id, assetId: asset2.id);

      final album3 = await ctx.newRemoteAlbum(ownerId: userId);
      final asset3 = await ctx.newRemoteAsset(ownerId: userId, createdAt: DateTime(2025, 1, 1));
      await ctx.newRemoteAlbumAsset(albumId: album3.id, assetId: asset3.id);

      final result = await sut.getSortedAlbumIds([
        album1.id,
        album2.id,
        album3.id,
      ], aggregation: AssetDateAggregation.start);

      expect(result, [album1.id, album2.id, album3.id]);
    });

    test('handles album with multiple assets correctly', () async {
      final album1 = await ctx.newRemoteAlbum(ownerId: userId);
      // Album 1 has 5 assets from Jan 5 to Jan 25
      final asset1 = await ctx.newRemoteAsset(ownerId: userId, createdAt: DateTime(2024, 1, 5));
      final asset2 = await ctx.newRemoteAsset(ownerId: userId, createdAt: DateTime(2024, 1, 10));
      final asset3 = await ctx.newRemoteAsset(ownerId: userId, createdAt: DateTime(2024, 1, 15));
      final asset4 = await ctx.newRemoteAsset(ownerId: userId, createdAt: DateTime(2024, 1, 20));
      final asset5 = await ctx.newRemoteAsset(ownerId: userId, createdAt: DateTime(2024, 1, 25));
      await ctx.newRemoteAlbumAsset(albumId: album1.id, assetId: asset1.id);
      await ctx.newRemoteAlbumAsset(albumId: album1.id, assetId: asset2.id);
      await ctx.newRemoteAlbumAsset(albumId: album1.id, assetId: asset3.id);
      await ctx.newRemoteAlbumAsset(albumId: album1.id, assetId: asset4.id);
      await ctx.newRemoteAlbumAsset(albumId: album1.id, assetId: asset5.id);

      final album2 = await ctx.newRemoteAlbum(ownerId: userId);
      final asset6 = await ctx.newRemoteAsset(ownerId: userId, createdAt: DateTime(2024, 1, 1));
      await ctx.newRemoteAlbumAsset(albumId: album2.id, assetId: asset6.id);

      final resultStart = await sut.getSortedAlbumIds([album1.id, album2.id], aggregation: AssetDateAggregation.start);

      // album2 (Jan 1) should come before album1 (Jan 5)
      expect(resultStart, [album2.id, album1.id]);

      final resultEnd = await sut.getSortedAlbumIds([album1.id, album2.id], aggregation: AssetDateAggregation.end);

      // album2 (Jan 1) should come before album1 (Jan 25)
      expect(resultEnd, [album2.id, album1.id]);
    });
  });

  group('getAlbumMembers', () {
    test('returns owner, editor, and viewer with roles', () async {
      final owner = await ctx.newUser();
      final editor = await ctx.newUser();
      final viewer = await ctx.newUser();
      final album = await ctx.newRemoteAlbum(ownerId: owner.id);
      await ctx.newRemoteAlbumUser(albumId: album.id, userId: editor.id, role: AlbumUserRole.editor);
      await ctx.newRemoteAlbumUser(albumId: album.id, userId: viewer.id, role: AlbumUserRole.viewer);

      final members = await sut.getAlbumMembers(album.id);

      expect(members, hasLength(3));
      expect(members.first.user.id, owner.id);
      expect(members.first.role, AlbumUserRole.owner);
      expect(members.map((member) => member.role), containsAll([AlbumUserRole.editor, AlbumUserRole.viewer]));
    });

    test('indexes members for every album', () async {
      final owner = await ctx.newUser();
      final other = await ctx.newUser();
      final album1 = await ctx.newRemoteAlbum(ownerId: owner.id);
      final album2 = await ctx.newRemoteAlbum(ownerId: owner.id);
      await ctx.newRemoteAlbumUser(albumId: album2.id, userId: other.id, role: AlbumUserRole.viewer);

      final membersByAlbumId = await sut.getAlbumMembersByAlbumId();

      expect(membersByAlbumId[album1.id], hasLength(1));
      expect(membersByAlbumId[album2.id], hasLength(2));
      expect(membersByAlbumId[album2.id]!.any((member) => member.user.id == other.id), isTrue);
    });
  });

  group('asset share overlay data', () {
    test('loads shared album people from containing albums and remoteAlbumUser', () async {
      final owner = await ctx.newUser();
      final editor = await ctx.newUser();
      final album = await ctx.newRemoteAlbum(ownerId: owner.id, name: 'Family');
      await ctx.newRemoteAlbumUser(albumId: album.id, userId: editor.id, role: AlbumUserRole.editor);
      final asset = await ctx.newRemoteAsset(ownerId: owner.id);
      await ctx.newRemoteAlbumAsset(albumId: album.id, assetId: asset.id);

      final albums = await sut.getAlbumsContainingAsset(asset.id);
      final membersByAlbumId = await sut.getAlbumMembersByAlbumId(albumIds: [for (final item in albums) item.id]);
      final overlay = buildAssetShareOverlay(albums: albums, membersByAlbumId: membersByAlbumId);

      expect(overlay.albumNames, ['Family']);
      expect(overlay.people.map((user) => user.id), containsAll([owner.id, editor.id]));
    });
  });

  group('search access filters', () {
    test('resolves Shared with and I am album ids from remoteAlbumUser', () async {
      final me = await ctx.newUser();
      final papa = await ctx.newUser();
      final owned = await ctx.newRemoteAlbum(ownerId: me.id, name: 'Owned');
      await ctx.newRemoteAlbumUser(albumId: owned.id, userId: papa.id, role: AlbumUserRole.editor);
      final shared = await ctx.newRemoteAlbum(ownerId: papa.id, name: 'Shared');
      await ctx.newRemoteAlbumUser(albumId: shared.id, userId: me.id, role: AlbumUserRole.viewer);

      expect(await sut.getAlbumIdsForSearchAccess(currentUserId: me.id, sharedWithMe: true), [shared.id]);
      expect(
        await sut.getAlbumIdsForSearchAccess(currentUserId: me.id, sharedWithUserId: papa.id),
        unorderedEquals([owned.id, shared.id]),
      );
      expect(await sut.getAlbumIdsForSearchAccess(currentUserId: me.id, iAmRole: AlbumUserRole.owner), [owned.id]);
      expect(await sut.getAlbumIdsForSearchAccess(currentUserId: me.id, iAmRole: AlbumUserRole.viewer), [shared.id]);
      expect(
        await sut.getAlbumIdsForSearchAccess(
          currentUserId: me.id,
          sharedWithUserId: papa.id,
          iAmRole: AlbumUserRole.viewer,
        ),
        [shared.id],
      );
    });

    test('loads photos from matching albums through remoteAlbumAsset', () async {
      final me = await ctx.newUser();
      final papa = await ctx.newUser();
      final shared = await ctx.newRemoteAlbum(ownerId: papa.id, name: 'Shared');
      await ctx.newRemoteAlbumUser(albumId: shared.id, userId: me.id, role: AlbumUserRole.viewer);
      final kept = await ctx.newRemoteAsset(ownerId: papa.id);
      final otherAlbum = await ctx.newRemoteAlbum(ownerId: me.id, name: 'Mine');
      final other = await ctx.newRemoteAsset(ownerId: me.id);
      await ctx.newRemoteAlbumAsset(albumId: shared.id, assetId: kept.id);
      await ctx.newRemoteAlbumAsset(albumId: otherAlbum.id, assetId: other.id);

      final albumIds = await sut.getAlbumIdsForSearchAccess(currentUserId: me.id, sharedWithMe: true);
      final assets = await sut.getAssetsForSearchAccess(albumIds: albumIds);

      expect(assets.map((asset) => asset.id), [kept.id]);
    });
  });

  group('album roles and favorites', () {
    test('stores the selected role when adding album members', () async {
      final owner = await ctx.newUser();
      final viewer = await ctx.newUser();
      final album = await ctx.newRemoteAlbum(ownerId: owner.id);

      await sut.addUsers(album.id, [viewer.id], role: AlbumUserRole.viewer);

      expect(await sut.getUserRole(album.id, viewer.id), AlbumUserRole.viewer);
    });

    test('updates an existing member role', () async {
      final owner = await ctx.newUser();
      final member = await ctx.newUser();
      final album = await ctx.newRemoteAlbum(ownerId: owner.id);
      await ctx.newRemoteAlbumUser(albumId: album.id, userId: member.id, role: AlbumUserRole.editor);

      await sut.updateUserRole(album.id, userId: member.id, role: AlbumUserRole.viewer);

      expect(await sut.getUserRole(album.id, member.id), AlbumUserRole.viewer);
    });

    test('returns only favorite assets that belong to the album', () async {
      final owner = await ctx.newUser();
      final album = await ctx.newRemoteAlbum(ownerId: owner.id);
      final favorite = await ctx.newRemoteAsset(ownerId: owner.id, isFavorite: true);
      final regular = await ctx.newRemoteAsset(ownerId: owner.id);
      final otherFavorite = await ctx.newRemoteAsset(ownerId: owner.id, isFavorite: true);
      await ctx.newRemoteAlbumAsset(albumId: album.id, assetId: favorite.id);
      await ctx.newRemoteAlbumAsset(albumId: album.id, assetId: regular.id);

      expect(await sut.getFavoriteAssetIds(album.id), [favorite.id]);
      expect(await sut.getFavoriteAssetIds(album.id), isNot(contains(otherFavorite.id)));
    });
  });
}
