import 'package:drift/drift.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:immich_mobile/data/db/main/table/remote/exif.drift.dart';
import 'package:immich_mobile/infrastructure/repositories/remote_asset.repository.dart';

import '../repository_context.dart';

void main() {
  late MediumRepositoryContext ctx;
  late RemoteAssetRepository sut;

  setUp(() {
    ctx = MediumRepositoryContext();
    sut = RemoteAssetRepository(ctx.db);
  });

  tearDown(() async {
    await ctx.dispose();
  });

  Future<void> addExif({
    required String assetId,
    required String city,
    double? latitude,
    double? longitude,
  }) {
    return ctx.db
        .into(ctx.db.remoteExifEntity)
        .insert(
          RemoteExifEntityCompanion.insert(
            assetId: assetId,
            city: Value(city),
            latitude: Value(latitude),
            longitude: Value(longitude),
          ),
        );
  }

  test('groups places with counts, newest thumbnails, and coordinates', () async {
    final user = await ctx.newUser();
    final older = await ctx.newRemoteAsset(ownerId: user.id, createdAt: DateTime(2026, 1, 1));
    final newer = await ctx.newRemoteAsset(ownerId: user.id, createdAt: DateTime(2026, 8, 1));
    final other = await ctx.newRemoteAsset(ownerId: user.id, createdAt: DateTime(2026, 3, 1));
    await addExif(assetId: older.id, city: 'Lyon', latitude: 45.76, longitude: 4.83);
    await addExif(assetId: newer.id, city: 'Lyon', latitude: 45.75, longitude: 4.84);
    await addExif(assetId: other.id, city: 'Nantes', latitude: 47.22, longitude: -1.55);

    final places = await sut.getPlaceSummaries(user.id);

    expect(places.map((place) => place.city), ['Lyon', 'Nantes']);
    final lyon = places.firstWhere((place) => place.city == 'Lyon');
    expect(lyon.assetCount, 2);
    expect(lyon.thumbnailAssetId, newer.id);
    expect(lyon.newestPhotoAt, DateTime(2026, 8, 1));
    expect(lyon.latitude, 45.75);
    expect(await sut.getPlaces(user.id), [('Lyon', newer.id), ('Nantes', other.id)]);
  });
}
