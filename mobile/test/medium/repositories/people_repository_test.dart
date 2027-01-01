import 'package:flutter_test/flutter_test.dart';
import 'package:immich_mobile/data/db/main/dao/person.dart';
import 'package:immich_mobile/domain/models/person.model.dart';

import '../repository_context.dart';

void main() {
  late MediumRepositoryContext ctx;
  late PeopleDatabaseRepository sut;

  setUp(() {
    ctx = MediumRepositoryContext();
    sut = PeopleDatabaseRepository(ctx.db);
  });

  tearDown(() async {
    await ctx.dispose();
  });

  group('watchPeopleForAsset', () {
    test('does not duplicate a person with multiple face records on the same asset', () async {
      // Regression check for #20585: a join on asset_face_entity returned one row
      // per face, so a person appeared twice in the asset details panel when the
      // same face was on the asset more than once (e.g., metadata import + ML)
      final user = await ctx.newUser();
      final asset = await ctx.newRemoteAsset(ownerId: user.id);

      final person = await ctx.newPerson(ownerId: user.id);
      await ctx.newFace(assetId: asset.id, personId: person.id);
      await ctx.newFace(assetId: asset.id, personId: person.id);

      final people = await sut.watchPeopleForAsset(asset.id).first;

      expect(people, hasLength(1));
      expect(people.single.id, person.id);
    });

    test('returns all distinct people of an asset', () async {
      final user = await ctx.newUser();
      final asset = await ctx.newRemoteAsset(ownerId: user.id);

      final person1 = await ctx.newPerson(ownerId: user.id);
      final person2 = await ctx.newPerson(ownerId: user.id);
      await ctx.newFace(assetId: asset.id, personId: person1.id);
      await ctx.newFace(assetId: asset.id, personId: person2.id);

      final people = await sut.watchPeopleForAsset(asset.id).first;

      expect(people, hasLength(2));
      expect(people.map((person) => person.id), containsAll([person1.id, person2.id]));
    });

    test('does not return hidden people', () async {
      final user = await ctx.newUser();
      final asset = await ctx.newRemoteAsset(ownerId: user.id);

      final hidden = await ctx.newPerson(ownerId: user.id, isHidden: true);
      await ctx.newFace(assetId: asset.id, personId: hidden.id);

      final people = await sut.watchPeopleForAsset(asset.id).first;

      expect(people, isEmpty);
    });

    test('getPeopleForAsset returns the same people as the watch query', () async {
      final user = await ctx.newUser();
      final asset = await ctx.newRemoteAsset(ownerId: user.id);
      final person = await ctx.newPerson(ownerId: user.id, name: 'Alice');
      await ctx.newFace(assetId: asset.id, personId: person.id);

      final people = await sut.getPeopleForAsset(asset.id);

      expect(people.map((item) => item.id), [person.id]);
    });

    test('does not return people from other assets', () async {
      final user = await ctx.newUser();
      final asset = await ctx.newRemoteAsset(ownerId: user.id);
      final otherAsset = await ctx.newRemoteAsset(ownerId: user.id);

      final person = await ctx.newPerson(ownerId: user.id);
      await ctx.newFace(assetId: otherAsset.id, personId: person.id);

      final people = await sut.watchPeopleForAsset(asset.id).first;

      expect(people, isEmpty);
    });
  });

  group('applyMerge', () {
    test('reassigns faces to the target person and deletes the sources', () async {
      final user = await ctx.newUser();
      final target = await ctx.newPerson(ownerId: user.id, name: 'Target');
      final source = await ctx.newPerson(ownerId: user.id, name: 'Source');
      final asset = await ctx.newRemoteAsset(ownerId: user.id);
      await ctx.newFace(assetId: asset.id, personId: source.id);

      await sut.applyMerge(
        target: Person(id: target.id, name: 'Target', updatedAt: DateTime.utc(2026, 5, 1)),
        sourceIds: [source.id],
      );

      expect(await sut.get(source.id), isNull);
      expect((await sut.get(target.id))?.name, 'Target');

      final faces = await ctx.db.select(ctx.db.assetFaceEntity).get();
      expect(faces.single.personId, target.id);
    });

    test('returns the face box for a person on an asset', () async {
      final user = await ctx.newUser();
      final person = await ctx.newPerson(ownerId: user.id, name: 'Ada');
      final asset = await ctx.newRemoteAsset(ownerId: user.id);
      final face = await ctx.newFace(assetId: asset.id, personId: person.id, imageWidth: 200, imageHeight: 100);

      final box = await sut.getFaceForPersonOnAsset(personId: person.id, assetId: asset.id);

      expect(box, isNotNull);
      expect(box!.imageWidth, 200);
      expect(box.imageHeight, 100);
      expect(box.x1, face.boundingBoxX1);
      expect(box.y1, face.boundingBoxY1);
      expect(box.x2, face.boundingBoxX2);
      expect(box.y2, face.boundingBoxY2);
    });
  });
}
