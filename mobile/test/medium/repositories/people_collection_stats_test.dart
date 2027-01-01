import 'package:flutter_test/flutter_test.dart';
import 'package:immich_mobile/data/db/main/dao/person.dart';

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

  test('returns photo counts and newest photo dates for visible people', () async {
    final user = await ctx.newUser();
    final older = await ctx.newRemoteAsset(ownerId: user.id, createdAt: DateTime(2026, 1, 1));
    final newer = await ctx.newRemoteAsset(ownerId: user.id, createdAt: DateTime(2026, 6, 1));
    final person = await ctx.newPerson(ownerId: user.id, name: 'Alice', birthDate: DateTime(1990, 5, 4));
    await ctx.newFace(assetId: older.id, personId: person.id);
    await ctx.newFace(assetId: newer.id, personId: person.id);

    final people = await sut.watchAllWithStats(minFaces: 1).first;

    expect(people, hasLength(1));
    expect(people.single.person.name, 'Alice');
    expect(people.single.person.birthDate, DateTime(1990, 5, 4));
    expect(people.single.assetCount, 2);
    expect(people.single.newestPhotoAt, DateTime.utc(2026, 6, 1));
  });
}
