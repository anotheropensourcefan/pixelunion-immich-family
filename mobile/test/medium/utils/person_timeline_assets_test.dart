import 'package:flutter_test/flutter_test.dart';
import 'package:immich_mobile/domain/models/asset/base_asset.model.dart';
import 'package:immich_mobile/domain/models/person.model.dart';
import 'package:immich_mobile/infrastructure/repositories/timeline.repository.dart';
import 'package:immich_mobile/utils/person_timeline_assets.dart';
import 'package:intl/date_symbol_data_local.dart';

import '../repository_context.dart';

void main() {
  late MediumRepositoryContext ctx;
  late TimelineRepository repository;

  setUpAll(() async {
    await initializeDateFormatting();
  });

  setUp(() {
    ctx = MediumRepositoryContext();
    repository = TimelineRepository(ctx.db);
  });

  tearDown(() async {
    await ctx.dispose();
  });

  test('returns a person\'s photos immediately from Drift', () async {
    final user = await ctx.newUser();
    final person = await ctx.newPerson(ownerId: user.id, name: 'Alice');
    final first = await ctx.newRemoteAsset(ownerId: user.id, createdAt: DateTime.utc(2024, 9, 3));
    final second = await ctx.newRemoteAsset(ownerId: user.id, createdAt: DateTime.utc(2024, 9, 2));
    await ctx.newFace(assetId: first.id, personId: person.id);
    await ctx.newFace(assetId: second.id, personId: person.id);

    final assets = await loadPersonTimelineAssets(repository, userId: user.id, personId: person.id);

    expect(assets.map((asset) => (asset as RemoteAsset).id), [first.id, second.id]);
  });

  test('pages through every matching asset', () async {
    final user = await ctx.newUser();
    final person = await ctx.newPerson(ownerId: user.id, name: 'Alice');
    final assets = [
      await ctx.newRemoteAsset(ownerId: user.id, createdAt: DateTime.utc(2024, 9, 3)),
      await ctx.newRemoteAsset(ownerId: user.id, createdAt: DateTime.utc(2024, 9, 2)),
      await ctx.newRemoteAsset(ownerId: user.id, createdAt: DateTime.utc(2024, 9, 1)),
    ];
    for (final asset in assets) {
      await ctx.newFace(assetId: asset.id, personId: person.id);
    }

    final loaded = await loadPersonTimelineAssets(repository, userId: user.id, personId: person.id, pageSize: 2);

    expect(loaded.map((asset) => (asset as RemoteAsset).id), assets.map((asset) => asset.id));
  });

  test('does not include assets for a different person', () async {
    final user = await ctx.newUser();
    final person = await ctx.newPerson(ownerId: user.id, name: 'Alice');
    final other = await ctx.newPerson(ownerId: user.id, name: 'Bob');
    final asset = await ctx.newRemoteAsset(ownerId: user.id);
    final otherAsset = await ctx.newRemoteAsset(ownerId: user.id);
    await ctx.newFace(assetId: asset.id, personId: person.id);
    await ctx.newFace(assetId: otherAsset.id, personId: other.id);

    final loaded = await loadPersonTimelineAssets(repository, userId: user.id, personId: person.id);

    expect(loaded.map((asset) => (asset as RemoteAsset).id), [asset.id]);
  });

  test('includes source photos on the target person after a merge', () async {
    final user = await ctx.newUser();
    final target = await ctx.newPerson(ownerId: user.id, name: 'Target');
    final source = await ctx.newPerson(ownerId: user.id, name: 'Source');
    final targetAsset = await ctx.newRemoteAsset(ownerId: user.id, createdAt: DateTime.utc(2024, 9, 3));
    final sourceAsset = await ctx.newRemoteAsset(ownerId: user.id, createdAt: DateTime.utc(2024, 9, 2));
    await ctx.newFace(assetId: targetAsset.id, personId: target.id);
    await ctx.newFace(assetId: sourceAsset.id, personId: source.id);

    await ctx.db.peopleDatabaseRepository.applyMerge(
      target: Person(id: target.id, name: 'Target'),
      sourceIds: [source.id],
    );

    final loaded = await loadPersonTimelineAssets(repository, userId: user.id, personId: target.id);

    expect(loaded.map((asset) => (asset as RemoteAsset).id), [targetAsset.id, sourceAsset.id]);
  });
}
