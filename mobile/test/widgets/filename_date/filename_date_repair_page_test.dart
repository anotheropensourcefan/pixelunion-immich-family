import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:immich_mobile/constants/locales.dart';
import 'package:immich_mobile/data/db/main/table/remote/asset.drift.dart';
import 'package:immich_mobile/data/db/main/table/remote/exif.drift.dart';
import 'package:immich_mobile/domain/models/user.model.dart';
import 'package:immich_mobile/domain/services/store.service.dart';
import 'package:immich_mobile/entities/store.entity.dart';
import 'package:immich_mobile/generated/codegen_loader.g.dart';
import 'package:immich_mobile/infrastructure/repositories/settings.repository.dart';
import 'package:immich_mobile/infrastructure/repositories/store.repository.dart';
import 'package:immich_mobile/presentation/pages/filename_date_repair.page.dart';
import 'package:immich_mobile/providers/infrastructure/asset.provider.dart';
import 'package:immich_mobile/providers/infrastructure/db.provider.dart';
import 'package:immich_mobile/providers/user.provider.dart';
import 'package:immich_mobile/services/action.service.dart';
import 'package:immich_ui/immich_ui.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:mocktail/mocktail.dart';
import 'package:timezone/data/latest.dart';

import '../../medium/repository_context.dart';
import '../../service.mocks.dart';
import '../../test_utils.dart';
import '../../unit/factories/user_factory.dart';

class MockActionService extends Mock implements ActionService {}

void main() {
  late MediumRepositoryContext ctx;
  late MockUserService userService;
  late UserDto user;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    TestUtils.init();
    initializeTimeZones();
    await initializeDateFormatting('en');
  });

  setUp(() async {
    ctx = MediumRepositoryContext();
    await StoreService.init(storeRepository: StoreRepository(ctx.db), listenUpdates: false);
    await SettingsRepository.ensureInitialized(ctx.db);

    final dbUser = await ctx.newUser();
    user = UserFactory.createDto(id: dbUser.id);
    userService = MockUserService();
    when(() => userService.tryGetMyUser()).thenReturn(user);
    when(() => userService.watchMyUser()).thenAnswer((_) => const Stream.empty());
  });

  tearDown(() async {
    await SettingsRepository.reset();
    await Store.dispose();
    await ctx.dispose();
  });

  Future<void> pumpRepairPage(WidgetTester tester) async {
    await tester.pumpWidget(
      EasyLocalization(
        supportedLocales: locales.values.toList(),
        path: translationsPath,
        startLocale: locales.values.first,
        fallbackLocale: locales.values.first,
        saveLocale: false,
        useFallbackTranslations: true,
        assetLoader: const CodegenLoader(),
        child: ProviderScope(
          overrides: [
            driftProvider.overrideWithValue(ctx.db),
            assetServiceProvider.overrideWithValue(MockAssetService()),
            actionServiceProvider.overrideWithValue(MockActionService()),
            currentUserProvider.overrideWith((ref) => CurrentUserProvider(userService)),
          ],
          child: Builder(
            builder: (context) => MaterialApp(
              debugShowCheckedModeBanner: false,
              scaffoldMessengerKey: scaffoldMessengerKey,
              localizationsDelegates: context.localizationDelegates,
              supportedLocales: context.supportedLocales,
              locale: context.locale,
              home: const FilenameDateRepairPage(),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pumpAndSettle();
  }

  testWidgets('Fix photo dates opens and finishes the filename scan', (tester) async {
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

    await pumpRepairPage(tester);

    expect(tester.takeException(), isNull);
    expect(find.text('Error occurred'), findsNothing);
    expect(find.text('Fix photo dates'), findsOneWidget);
    expect(find.textContaining('Photos whose names contain a date'), findsOneWidget);
    expect(find.text('Tutorial'), findsOneWidget);

    await tester.tap(find.text('Tutorial'));
    await tester.pumpAndSettle();
    expect(find.text('How filename date patterns work'), findsOneWidget);
    expect(find.textContaining('raw regular expression format only'), findsOneWidget);
    expect(find.text(r'\d'), findsWidgets);
    expect(find.text('{2}'), findsWidgets);
    expect(find.textContaining('(?<year>)'), findsWidgets);
    expect(find.textContaining('Year, month, and day groups are required.'), findsOneWidget);
    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Advanced'));
    await tester.tap(find.text('Advanced'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Add custom regex'));
    await tester.tap(find.text('Add custom regex'));
    await tester.pumpAndSettle();
    expect(find.text('(?<year>) (?<month>) (?<day>)'), findsOneWidget);
    expect(find.text(r'\d'), findsWidgets);
    expect(find.text('{2}'), findsOneWidget);
    expect(find.text('(?<year>)'), findsOneWidget);
    expect(find.text('(?<month>)'), findsOneWidget);
    expect(find.text('(?<day>)'), findsOneWidget);
    expect(find.text('(?<hour>)'), findsOneWidget);
    expect(find.text('YY'), findsNothing);
    expect(find.text('YYYY'), findsNothing);
  });

  testWidgets('Fix photo dates opens when a dated photo has no localDateTime', (tester) async {
    final remote = await ctx.newRemoteAsset(ownerId: user.id, createdAt: DateTime.utc(2020, 1, 1, 8));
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

    await pumpRepairPage(tester);

    expect(tester.takeException(), isNull);
    expect(find.text('Error occurred'), findsNothing);
    expect(find.text('Fix photo dates'), findsOneWidget);
    expect(find.textContaining('Photos whose names contain a date'), findsOneWidget);
  });
}
