import 'package:drift/drift.dart';
import 'package:immich_mobile/data/db/main/dao/person.drift.dart';
import 'package:immich_mobile/data/db/main/database.dart';
import 'package:immich_mobile/data/db/main/table/people/asset_face.drift.dart';
import 'package:immich_mobile/data/db/main/table/people/person.drift.dart';
import 'package:immich_mobile/domain/models/asset/base_asset.model.dart';
import 'package:immich_mobile/domain/models/people_sort.dart';
import 'package:immich_mobile/domain/models/person.model.dart';

@DriftAccessor()
class PeopleDatabaseRepository extends DatabaseAccessor<Drift> with $PeopleDatabaseRepositoryMixin {
  PeopleDatabaseRepository(super.attachedDatabase);

  Drift get _db => attachedDatabase;

  /// The person for the given [personId], if any
  Stream<Person?> watchPerson(String personId) {
    final query = _db.select(_db.personEntity)..where((row) => row.id.equals(personId));

    return query.map((row) => row.toDto()).watchSingleOrNull();
  }

  /// The person for the given [personId], if any
  Future<Person?> get(String personId) async {
    final query = _db.select(_db.personEntity)..where((row) => row.id.equals(personId));
    final row = await query.getSingleOrNull();
    return row?.toDto();
  }

  /// Visible people that already have a name, including those below the face-count threshold.
  Future<List<Person>> getVisibleNamed() async {
    final query = _db.select(_db.personEntity)..where((row) => row.isHidden.equals(false) & row.name.equals('').not());
    final rows = await query.get();
    return rows.map((row) => row.toDto()).toList();
  }

  /// The people associated with a given [assetId]
  Stream<List<Person>> watchPeopleForAsset(String assetId) {
    // An asset can have multiple face records for the same person (e.g., metadata
    // imports alongside ML detections). Use a subquery instead of a join so each
    // person is returned once, regardless of how many of their faces are on the asset
    final faceQuery = _db.assetFaceEntity.selectOnly()
      ..addColumns([_db.assetFaceEntity.personId])
      ..where(
        _db.assetFaceEntity.assetId.equals(assetId) &
            _db.assetFaceEntity.isVisible.equals(true) &
            _db.assetFaceEntity.deletedAt.isNull(),
      );

    final query = _db.select(_db.personEntity)
      ..where((row) => row.id.isInQuery(faceQuery) & row.isHidden.equals(false));

    return query.map((row) => row.toDto()).watch();
  }

  /// Snapshot of [watchPeopleForAsset] for one-shot UI such as the profile-picture picker.
  Future<List<Person>> getPeopleForAsset(String assetId) async {
    final faceQuery = _db.assetFaceEntity.selectOnly()
      ..addColumns([_db.assetFaceEntity.personId])
      ..where(
        _db.assetFaceEntity.assetId.equals(assetId) &
            _db.assetFaceEntity.isVisible.equals(true) &
            _db.assetFaceEntity.deletedAt.isNull(),
      );

    final query = _db.select(_db.personEntity)
      ..where((row) => row.id.isInQuery(faceQuery) & row.isHidden.equals(false));

    final rows = await query.get();
    return rows.map((row) => row.toDto()).toList();
  }

  /// Visible face for [personId] on [assetId], if any.
  Future<FaceBox?> getFaceForPersonOnAsset({required String personId, required String assetId}) async {
    final query = _db.select(_db.assetFaceEntity)
      ..where(
        (row) =>
            row.personId.equals(personId) &
            row.assetId.equals(assetId) &
            row.isVisible.equals(true) &
            row.deletedAt.isNull(),
      )
      ..limit(1);

    final row = await query.getSingleOrNull();
    if (row == null) {
      return null;
    }

    return FaceBox(
      imageWidth: row.imageWidth,
      imageHeight: row.imageHeight,
      x1: row.boundingBoxX1,
      y1: row.boundingBoxY1,
      x2: row.boundingBoxX2,
      y2: row.boundingBoxY2,
    );
  }

  /// All known people with a known associated face and asset
  ///
  /// If [minFaces] is provided (defaults to 3), restrict to people having at least that many unique face entries
  Stream<List<Person>> watchAll({int minFaces = 3}) {
    final people = _db.personEntity;
    final faces = _db.assetFaceEntity;
    final assets = _db.remoteAssetEntity;

    final query =
        _db.select(people).join([
            innerJoin(faces, faces.personId.equalsExp(people.id)),
            innerJoin(assets, assets.id.equalsExp(faces.assetId)),
          ])
          ..where(
            people.isHidden.equals(false) &
                assets.deletedAt.isNull() &
                assets.visibility.equalsValue(AssetVisibility.timeline) &
                faces.isVisible.equals(true) &
                faces.deletedAt.isNull(),
          )
          ..groupBy([people.id], having: faces.id.count().isBiggerOrEqualValue(minFaces) | people.name.equals('').not())
          ..orderBy([
            OrderingTerm(expression: people.name.equals('').not(), mode: OrderingMode.desc),
            OrderingTerm(expression: faces.id.count(), mode: OrderingMode.desc),
          ]);

    return query.map((row) {
      final person = row.readTable(people);
      return person.toDto();
    }).watch();
  }

  /// Same people as [watchAll], with photo counts and newest photo dates for sorting.
  Stream<List<PersonCollectionItem>> watchAllWithStats({int minFaces = 3}) {
    final people = _db.personEntity;
    final faces = _db.assetFaceEntity;
    final assets = _db.remoteAssetEntity;
    final assetCount = assets.id.count(distinct: true);
    final newestPhotoAt = assets.createdAt.max();

    final query =
        _db.select(people).join([
            innerJoin(faces, faces.personId.equalsExp(people.id)),
            innerJoin(assets, assets.id.equalsExp(faces.assetId)),
          ])
          ..addColumns([assetCount, newestPhotoAt])
          ..where(
            people.isHidden.equals(false) &
                assets.deletedAt.isNull() &
                assets.visibility.equalsValue(AssetVisibility.timeline) &
                faces.isVisible.equals(true) &
                faces.deletedAt.isNull(),
          )
          ..groupBy([people.id], having: faces.id.count().isBiggerOrEqualValue(minFaces) | people.name.equals('').not())
          ..orderBy([
            OrderingTerm(expression: people.name.equals('').not(), mode: OrderingMode.desc),
            OrderingTerm(expression: faces.id.count(), mode: OrderingMode.desc),
          ]);

    return query.map((row) {
      final person = row.readTable(people);
      return PersonCollectionItem(
        person: person.toDto(),
        assetCount: row.read(assetCount) ?? 0,
        newestPhotoAt: row.read(newestPhotoAt),
      );
    }).watch();
  }

  Future<int> updateName(String personId, String name) {
    final query = _db.update(_db.personEntity)..where((row) => row.id.equals(personId));

    return query.write(PersonEntityCompanion(name: Value(name), updatedAt: Value(DateTime.now())));
  }

  Future<int> updateBirthday(String personId, DateTime birthday) {
    final query = _db.update(_db.personEntity)..where((row) => row.id.equals(personId));

    return query.write(PersonEntityCompanion(birthDate: Value(birthday), updatedAt: Value(DateTime.now())));
  }

  Future<int> updateFeatureFace(String personId, {required String assetId, DateTime? updatedAt}) {
    final query = _db.update(_db.personEntity)..where((row) => row.id.equals(personId));

    return query.write(
      PersonEntityCompanion(faceAssetId: Value(assetId), updatedAt: Value(updatedAt ?? DateTime.now())),
    );
  }

  /// Reassign faces from [sourceIds] onto [target], then delete the source people.
  Future<void> applyMerge({required Person target, required List<String> sourceIds}) {
    return _db.transaction(() async {
      if (sourceIds.isNotEmpty) {
        await (_db.update(
          _db.assetFaceEntity,
        )..where((row) => row.personId.isIn(sourceIds))).write(AssetFaceEntityCompanion(personId: Value(target.id)));
        await (_db.delete(_db.personEntity)..where((row) => row.id.isIn(sourceIds))).go();
      }

      await (_db.update(_db.personEntity)..where((row) => row.id.equals(target.id))).write(
        PersonEntityCompanion(
          name: Value(target.name),
          birthDate: Value(target.birthDate),
          updatedAt: Value(target.updatedAt ?? DateTime.now()),
        ),
      );
    });
  }
}

extension on PersonEntityData {
  Person toDto() => Person(id: id, updatedAt: updatedAt, name: name, birthDate: birthDate);
}
