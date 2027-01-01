import 'package:drift/drift.dart';
import 'package:immich_mobile/data/db/main/database.dart';
import 'package:immich_mobile/domain/models/asset/base_asset.model.dart';
import 'package:immich_mobile/domain/search/local_search_filter.dart';
import 'package:immich_mobile/models/search/search_filter.model.dart';

class LocalSearchFilterRepository {
  const LocalSearchFilterRepository(this._db);

  final Drift _db;

  Future<List<BaseAsset>> filterAssets(List<BaseAsset> assets, SearchFilter filter) async {
    if (assets.isEmpty) {
      return const [];
    }

    final ids = [
      for (final asset in assets)
        if (asset.remoteId != null && asset.remoteId!.isNotEmpty) asset.remoteId!,
    ];
    if (ids.isEmpty) {
      return assets;
    }

    final metadata = await _loadMetadata(ids);
    return [
      for (final asset in assets)
        if (asset.remoteId != null &&
            metadata[asset.remoteId!] != null &&
            localAssetMatchesFilter(metadata[asset.remoteId!]!, filter))
          asset,
    ];
  }

  Future<Map<String, LocalFilterAsset>> _loadMetadata(List<String> ids) async {
    final assets = await (_db.select(_db.remoteAssetEntity)..where((row) => row.id.isIn(ids))).get();
    final exifs = await (_db.select(_db.remoteExifEntity)..where((row) => row.assetId.isIn(ids))).get();
    final faces = await (_db.select(_db.assetFaceEntity)
          ..where((row) => row.assetId.isIn(ids) & row.isVisible.equals(true) & row.deletedAt.isNull()))
        .get();
    final albumRows = await (_db.select(_db.remoteAlbumAssetEntity)..where((row) => row.assetId.isIn(ids))).get();

    final exifById = {for (final exif in exifs) exif.assetId: exif};
    final peopleById = <String, Set<String>>{};
    for (final face in faces) {
      final personId = face.personId;
      if (personId == null || personId.isEmpty) {
        continue;
      }
      peopleById.putIfAbsent(face.assetId, () => <String>{}).add(personId);
    }
    final albumsById = <String, Set<String>>{};
    for (final row in albumRows) {
      albumsById.putIfAbsent(row.assetId, () => <String>{}).add(row.albumId);
    }

    return {
      for (final asset in assets)
        asset.id: LocalFilterAsset(
          id: asset.id,
          name: asset.name,
          type: asset.type,
          createdAt: asset.createdAt,
          isFavorite: asset.isFavorite,
          visibility: asset.visibility,
          rating: exifById[asset.id]?.rating,
          city: exifById[asset.id]?.city,
          state: exifById[asset.id]?.state,
          country: exifById[asset.id]?.country,
          make: exifById[asset.id]?.make,
          model: exifById[asset.id]?.model,
          description: exifById[asset.id]?.description,
          personIds: peopleById[asset.id] ?? const {},
          albumIds: albumsById[asset.id] ?? const {},
        ),
    };
  }
}
