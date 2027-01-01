import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:immich_mobile/data/server/person.dart';
import 'package:immich_mobile/data/store.dart';
import 'package:immich_mobile/data/store/person.dart';
import 'package:immich_mobile/domain/models/person.model.dart';
import 'package:immich_mobile/providers/infrastructure/db.provider.dart';
import 'package:mocktail/mocktail.dart';

import '../../medium/repository_context.dart';

class _MockPersonApi extends Mock implements PersonApiRepository {}

void main() {
  late MediumRepositoryContext ctx;
  late _MockPersonApi api;
  late ProviderContainer container;

  setUpAll(() {
    registerFallbackValue(<String>[]);
  });

  setUp(() {
    ctx = MediumRepositoryContext();
    api = _MockPersonApi();
    container = ProviderContainer(
      overrides: [
        driftProvider.overrideWithValue(ctx.db),
        personApiRepositoryProvider.overrideWithValue(api),
        // No stored preferences: the default minimum face count applies
        Store.userMetadata.preferences().overrideWith((ref) => Stream.value(null)),
      ],
    );
    addTearDown(container.dispose);
    addTearDown(ctx.dispose);
  });

  Future<Person?> byId(String personId) => container.read(Store.people.byId(personId).future);

  test('forAsset serves the people on the asset', () async {
    final user = await ctx.newUser();
    final asset = await ctx.newRemoteAsset(ownerId: user.id);
    final person = await ctx.newPerson(ownerId: user.id);
    await ctx.newFace(assetId: asset.id, personId: person.id);

    final people = await container.read(Store.people.forAsset(asset.id).future);

    expect(people.map((p) => p.id), [person.id]);
  });

  test('all serves named people, hiding unnamed ones lacking the face count', () async {
    final user = await ctx.newUser();
    final asset = await ctx.newRemoteAsset(ownerId: user.id);
    final named = await ctx.newPerson(ownerId: user.id, name: 'Alice');
    final unnamed = await ctx.newPerson(ownerId: user.id, name: '');

    await ctx.newFace(assetId: asset.id, personId: named.id);
    await ctx.newFace(assetId: asset.id, personId: unnamed.id);

    final people = await container.read(Store.people.all().future);

    expect(people.map((p) => p.id), [named.id]);
  });

  test('forAsset re-emits when a person is renamed', () async {
    final user = await ctx.newUser();
    final asset = await ctx.newRemoteAsset(ownerId: user.id);
    final person = await ctx.newPerson(ownerId: user.id, name: 'Old');
    await ctx.newFace(assetId: asset.id, personId: person.id);

    when(() => api.update(person.id, name: 'New')).thenAnswer((_) async => Person(id: person.id, name: 'New'));

    final renamed = Completer<void>();

    final provider = Store.people.forAsset(asset.id);
    container.listen(provider, (_, next) {
      if (next.valueOrNull?.single.name == 'New' && !renamed.isCompleted) {
        renamed.complete();
      }
    });
    await container.read(provider.future);

    await container.read(Store.people).updateName(person.id, 'New');

    await expectLater(renamed.future, completes);
  });

  test('forAsset does not push updates unnecessarily', () async {
    final user = await ctx.newUser();
    final asset = await ctx.newRemoteAsset(ownerId: user.id);
    final person = await ctx.newPerson(ownerId: user.id, name: 'Old');
    await ctx.newFace(assetId: asset.id, personId: person.id);

    var emissions = 0;

    final provider = Store.people.forAsset(asset.id);
    container.listen(provider, (_, _) => emissions += 1);
    await container.read(provider.future);

    await ctx.newPerson(ownerId: user.id, name: 'Unrelated');

    await pumpEventQueue();
    // Only should have received the first, loaded event
    expect(emissions, 1);
  });

  test('visibleNamed returns named people and skips hidden or unnamed people', () async {
    final user = await ctx.newUser();
    final named = await ctx.newPerson(ownerId: user.id, name: 'Marie');
    await ctx.newPerson(ownerId: user.id, name: '');
    await ctx.newPerson(ownerId: user.id, name: 'Hidden', isHidden: true);

    final people = await container.read(Store.people).visibleNamed();

    expect(people.map((person) => person.id), [named.id]);
  });

  test('updateName pushes to the server, then saves locally', () async {
    final user = await ctx.newUser();
    final person = await ctx.newPerson(ownerId: user.id, name: 'Old');

    when(() => api.update(person.id, name: 'New')).thenAnswer((_) async => Person(id: person.id, name: 'New'));

    await container.read(Store.people).updateName(person.id, 'New');

    verify(() => api.update(person.id, name: 'New')).called(1);
    expect((await byId(person.id))?.name, 'New');
  });

  test('updateName leaves the DB untouched when the server rejects', () async {
    final user = await ctx.newUser();
    final person = await ctx.newPerson(ownerId: user.id, name: 'Old');
    when(() => api.update(person.id, name: 'New')).thenThrow(Exception('rejected'));

    await expectLater(container.read(Store.people).updateName(person.id, 'New'), throwsException);

    expect((await byId(person.id))?.name, 'Old');
  });

  test('updateBirthday pushes to the server, then saves locally', () async {
    final user = await ctx.newUser();
    final person = await ctx.newPerson(ownerId: user.id);
    final birthday = DateTime.utc(1990, 4, 2);

    when(
      () => api.update(person.id, birthday: birthday),
    ).thenAnswer((_) async => Person(id: person.id, name: person.name, birthDate: birthday));

    await container.read(Store.people).updateBirthday(person.id, birthday);

    verify(() => api.update(person.id, birthday: birthday)).called(1);
    expect((await byId(person.id))?.birthDate, birthday);
  });

  test('updateFeatureFace pushes to the server, then saves locally', () async {
    final user = await ctx.newUser();
    final person = await ctx.newPerson(ownerId: user.id);
    final asset = await ctx.newRemoteAsset(ownerId: user.id);
    final updatedAt = DateTime.utc(2026, 4, 2);

    when(
      () => api.update(person.id, featureFaceAssetId: asset.id),
    ).thenAnswer((_) async => Person(id: person.id, name: person.name, updatedAt: updatedAt));

    final updated = await container.read(Store.people).updateFeatureFace(person.id, asset.id);

    verify(() => api.update(person.id, featureFaceAssetId: asset.id)).called(1);
    expect(updated.updatedAt, isNot(updatedAt));
    expect(updated.updatedAt!.isAfter(updatedAt), isTrue);
    expect((await byId(person.id))?.updatedAt, updated.updatedAt);
    expect(container.read(personFeaturedPreviewProvider)[person.id], asset.id);

    final row = await ctx.db.managers.personEntity.filter((p) => p.id.equals(person.id)).getSingle();
    expect(row.faceAssetId, asset.id);
  });

  test('updateFeatureFace leaves the DB untouched when the server rejects', () async {
    final user = await ctx.newUser();
    final person = await ctx.newPerson(ownerId: user.id);
    when(() => api.update(person.id, featureFaceAssetId: 'asset-1')).thenThrow(Exception('rejected'));

    await expectLater(container.read(Store.people).updateFeatureFace(person.id, 'asset-1'), throwsException);

    final row = await ctx.db.managers.personEntity.filter((p) => p.id.equals(person.id)).getSingle();
    expect(row.faceAssetId, isNull);
    expect(container.read(personFeaturedPreviewProvider)[person.id], isNull);
  });

  test('peopleOnAsset returns named and unnamed people on the photo', () async {
    final user = await ctx.newUser();
    final asset = await ctx.newRemoteAsset(ownerId: user.id);
    final named = await ctx.newPerson(ownerId: user.id, name: 'Alice');
    final unnamed = await ctx.newPerson(ownerId: user.id, name: '');
    await ctx.newFace(assetId: asset.id, personId: named.id);
    await ctx.newFace(assetId: asset.id, personId: unnamed.id);

    final people = await container.read(Store.people).peopleOnAsset(asset.id);

    expect(people.map((person) => person.id), containsAll([named.id, unnamed.id]));
  });

  test('merge pushes to the server, then reassigns faces and deletes source people', () async {
    final user = await ctx.newUser();
    final target = await ctx.newPerson(ownerId: user.id, name: 'Target');
    final source = await ctx.newPerson(ownerId: user.id, name: 'Source');
    final asset = await ctx.newRemoteAsset(ownerId: user.id);
    await ctx.newFace(assetId: asset.id, personId: source.id);

    when(() => api.merge(any())).thenAnswer((_) async => 2);
    when(() => api.get(target.id)).thenAnswer((_) async => Person(id: target.id, name: 'Target'));

    final merged = await container.read(Store.people).merge(targetId: target.id, sourceIds: [source.id]);

    final mergedIds = verify(() => api.merge(captureAny())).captured.single as List<String>;
    expect(mergedIds, [target.id, source.id]);
    expect(merged.id, target.id);
    expect(await byId(source.id), isNull);
    expect((await byId(target.id))?.name, 'Target');

    final faces = await ctx.db.select(ctx.db.assetFaceEntity).get();
    expect(faces, hasLength(1));
    expect(faces.single.personId, target.id);
  });

  test('merge still updates the local DB when refreshing the target person fails', () async {
    final user = await ctx.newUser();
    final target = await ctx.newPerson(ownerId: user.id, name: 'Target');
    final source = await ctx.newPerson(ownerId: user.id, name: 'Source');
    final asset = await ctx.newRemoteAsset(ownerId: user.id);
    await ctx.newFace(assetId: asset.id, personId: source.id);

    when(() => api.merge(any())).thenAnswer((_) async => 2);
    when(() => api.get(target.id)).thenThrow(Exception('refresh failed'));

    final merged = await container.read(Store.people).merge(targetId: target.id, sourceIds: [source.id]);

    expect(merged.id, target.id);
    expect(await byId(source.id), isNull);
    expect((await byId(target.id))?.name, 'Target');
  });

  test('merge still returns the target when refreshing the person body is incomplete', () async {
    final user = await ctx.newUser();
    final target = await ctx.newPerson(ownerId: user.id, name: 'Target');
    final source = await ctx.newPerson(ownerId: user.id, name: 'Source');
    final asset = await ctx.newRemoteAsset(ownerId: user.id);
    await ctx.newFace(assetId: asset.id, personId: source.id);

    when(() => api.merge(any())).thenAnswer((_) async => 2);
    when(() => api.get(target.id)).thenAnswer((_) async => Person(id: target.id, name: ''));

    final merged = await container.read(Store.people).merge(targetId: target.id, sourceIds: [source.id]);

    expect(merged.id, target.id);
    expect(merged.name, 'Target');
    expect(await byId(source.id), isNull);
    expect((await byId(target.id))?.name, 'Target');
  });

  test('merge leaves the DB untouched when the server rejects', () async {
    final user = await ctx.newUser();
    final target = await ctx.newPerson(ownerId: user.id, name: 'Target');
    final source = await ctx.newPerson(ownerId: user.id, name: 'Source');
    when(() => api.merge(any())).thenThrow(Exception('rejected'));

    await expectLater(container.read(Store.people).merge(targetId: target.id, sourceIds: [source.id]), throwsException);

    expect(await byId(source.id), isNotNull);
    expect(await byId(target.id), isNotNull);
  });
}
