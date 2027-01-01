import 'package:drift/drift.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:immich_mobile/data/db/main/table/remote/asset.drift.dart';
import 'package:immich_mobile/data/db/main/table/remote/exif.drift.dart';
import 'package:immich_mobile/domain/services/filename_date_repair.service.dart';
import 'package:immich_mobile/domain/services/store.service.dart';
import 'package:immich_mobile/entities/store.entity.dart';
import 'package:immich_mobile/infrastructure/repositories/settings.repository.dart';
import 'package:immich_mobile/infrastructure/repositories/store.repository.dart';
import 'package:immich_mobile/services/action.service.dart';
import 'package:mocktail/mocktail.dart';
import 'package:timezone/data/latest.dart';

import '../../../service.mocks.dart';
import '../../medium/repository_context.dart';

class MockActionService extends Mock implements ActionService {}

void main() {
  late MediumRepositoryContext ctx;
  late FilenameDateRepairService sut;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    initializeTimeZones();
  });

  setUp(() async {
    ctx = MediumRepositoryContext();
    await StoreService.init(storeRepository: StoreRepository(ctx.db), listenUpdates: false);
    await SettingsRepository.ensureInitialized(ctx.db);
    sut = FilenameDateRepairService(ctx.db, MockAssetService(), MockActionService());
  });

  tearDown(() async {
    await SettingsRepository.reset();
    await Store.dispose();
    await ctx.dispose();
  });

  test('scan succeeds for owned remote and local photos when settings are initialized', () async {
    expect(SettingsRepository.instance.appConfig.filenameDate.descriptionPattern, '');

    final user = await ctx.newUser();
    final remote = await ctx.newRemoteAsset(
      ownerId: user.id,
      localDateTime: DateTime(2020, 1, 1, 8),
      createdAt: DateTime(2020, 1, 1, 8),
    );
    await (ctx.db.update(ctx.db.remoteAssetEntity)..where((row) => row.id.equals(remote.id))).write(
      const RemoteAssetEntityCompanion(name: Value('20261218 photo de mamie.jpg')),
    );
    await ctx.db
        .into(ctx.db.remoteExifEntity)
        .insert(
          RemoteExifEntityCompanion(
            assetId: Value(remote.id),
            dateTimeOriginal: Value(DateTime.utc(2020, 1, 1, 7)),
            timeZone: const Value('UTC+01:00'),
            description: const Value('Family photo'),
          ),
        );

    final album = await ctx.newRemoteAlbum(ownerId: user.id);
    await ctx.newRemoteAlbumAsset(albumId: album.id, assetId: remote.id);
    await ctx.newLocalAsset(name: 'holiday.jpg', createdAt: DateTime(2021, 6, 2, 9));

    final result = await sut.scan(user.id);

    expect(result.groups, isNotEmpty);
    expect(result.groups.expand((group) => group.candidates).map((candidate) => candidate.asset.name), [
      '20261218 photo de mamie.jpg',
    ]);
    expect(result.unmatched.map((item) => item.asset.name), contains('holiday.jpg'));
    expect(result.groups.expand((group) => group.candidates).single.asset.albumIds, [album.id]);
  });
}
