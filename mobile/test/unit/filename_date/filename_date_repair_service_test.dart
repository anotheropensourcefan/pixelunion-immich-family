import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:flutter_test/flutter_test.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:immich_mobile/data/db/main/table/remote/asset.drift.dart';
import 'package:immich_mobile/data/db/main/table/remote/exif.drift.dart';
import 'package:immich_mobile/domain/filename_date/filename_date_parser.dart';
import 'package:immich_mobile/domain/filename_date/filename_date_scanner.dart';
import 'package:immich_mobile/domain/filename_date/filename_date_tokens.dart';
import 'package:immich_mobile/domain/models/store.model.dart';
import 'package:immich_mobile/domain/services/filename_date_repair.service.dart';
import 'package:immich_mobile/domain/services/store.service.dart';
import 'package:immich_mobile/entities/store.entity.dart';
import 'package:immich_mobile/infrastructure/repositories/settings.repository.dart';
import 'package:immich_mobile/infrastructure/repositories/store.repository.dart';
import 'package:immich_mobile/providers/infrastructure/asset.provider.dart';
import 'package:immich_mobile/providers/infrastructure/db.provider.dart';
import 'package:immich_mobile/providers/infrastructure/filename_date_repair.provider.dart';
import 'package:immich_mobile/services/action.service.dart';
import 'package:mocktail/mocktail.dart';
import 'package:timezone/data/latest.dart';

import '../../medium/repository_context.dart';
import '../../service.mocks.dart';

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
    try {
      await Store.dispose();
    } on UnsupportedError {
      // Store is not initialized before the first test.
    }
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

    expect(() => visibleFilenameDateGroups(result, datesToFixOnly: true), returnsNormally);
    expect(() => visibleFilenameDateUnmatched(result.unmatched, datesToFixOnly: true), returnsNormally);
  });

  test('scan succeeds when the library is empty', () async {
    final user = await ctx.newUser();
    final result = await sut.scan(user.id);
    expect(result.groups, isEmpty);
    expect(result.unmatched, isEmpty);
  });

  test('scan succeeds for a dated filename that has no localDateTime', () async {
    final user = await ctx.newUser();
    final remote = await ctx.newRemoteAsset(
      ownerId: user.id,
      createdAt: DateTime.utc(2020, 1, 1, 8),
    );
    await (ctx.db.update(ctx.db.remoteAssetEntity)..where((row) => row.id.equals(remote.id))).write(
      const RemoteAssetEntityCompanion(name: Value('IMG_20240102_153045.jpg'), localDateTime: Value(null)),
    );
    await ctx.db
        .into(ctx.db.remoteExifEntity)
        .insert(
          RemoteExifEntityCompanion(
            assetId: Value(remote.id),
            dateTimeOriginal: Value(DateTime.utc(2020, 1, 1, 7)),
            timeZone: const Value('Europe/Paris'),
          ),
        );

    final result = await sut.scan(user.id);
    expect(result.groups.single.pattern.id, 'camera-ymdhms');
    expect(result.groups.single.candidates.single.asset.name, 'IMG_20240102_153045.jpg');
  });

  test('notifier scan used by Fix photo dates succeeds against Drift', () async {
    final user = await ctx.newUser();
    await ctx.newRemoteAsset(ownerId: user.id, localDateTime: DateTime(2020, 1, 1, 8));

    final container = ProviderContainer(
      overrides: [
        driftProvider.overrideWithValue(ctx.db),
        assetServiceProvider.overrideWithValue(MockAssetService()),
        actionServiceProvider.overrideWithValue(MockActionService()),
      ],
    );
    try {
      await container.read(filenameDateRepairProvider.notifier).scan(user.id);

      final state = container.read(filenameDateRepairProvider);
      expect(state.loading, isFalse);
      expect(state.scan, isNotNull);
    } finally {
      container.dispose();
    }
  });

  test('migrates a saved YYMMDD token pattern so scans keep matching', () async {
    await Store.dispose();
    await StoreService.init(storeRepository: StoreRepository(ctx.db), listenUpdates: false);
    await Store.put(
      StoreKey.filenameDateCustomPatterns,
      '[{"id":"custom-yy","label":"YYMMDD","regex":"YYMMDD"}]',
    );
    final user = await ctx.newUser();
    await ctx.newLocalAsset(name: '030123  confiture.png', createdAt: DateTime(2020, 1, 1, 8));

    final result = await sut.scan(user.id);
    final custom = sut.loadPatterns().firstWhere((pattern) => pattern.id == 'custom-yy');
    expect(custom.regex, filenameDateTokensToRegex('YYMMDD'));
    expect(custom.label, filenameDateTokensToRegex('YYMMDD'));
    expect(result.groups.map((group) => group.pattern.id), contains('custom-yy'));
    expect(
      result.groups.firstWhere((group) => group.pattern.id == 'custom-yy').candidates.single.match.year,
      2003,
    );
    expect(builtinFilenameDatePatterns, isNotEmpty);
    expect(matchFilenameDate('20261218 photo de mamie.jpg', builtinFilenameDatePatterns[3])?.day, 18);
  });
}
