import 'package:collection/collection.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:immich_mobile/data/server/person.dart';
import 'package:immich_mobile/data/store/user_metadata.dart';
import 'package:immich_mobile/data/store/util/cache.dart';
import 'package:immich_mobile/domain/models/people_sort.dart';
import 'package:immich_mobile/domain/models/person.model.dart';
import 'package:immich_mobile/providers/infrastructure/db.provider.dart';
import 'package:immich_mobile/utils/debug_print.dart';

/// People representing collections of faces and assets
///
/// State is stored in the local DB, while mutations are pushed to both HTTP and DB
extension type const PersonStore._(Provider<PersonMutations> _provider) implements Provider<PersonMutations> {
  /// Internal: access through `Store.people`
  static final PersonStore instance = PersonStore._(Provider((ref) => PersonMutations._(ref)));

  /// Get the person specified by [personId]
  ///
  /// **NOTE:** This is only reactive to the local DB
  AutoDisposeStreamProvider<Person?> byId(String personId) => _byIdProvider(personId);

  /// Get the people present in the asset [assetId]
  ///
  /// **NOTE:** This is only reactive to the local DB
  AutoDisposeStreamProvider<List<Person>> forAsset(String assetId) => _forAssetProvider(assetId);

  /// Get all known people, honoring the user's minimum detected face count preference
  ///
  /// **NOTE:** This only hits the local DB
  AutoDisposeStreamProvider<List<Person>> all() => _allProvider;

  /// People with photo counts and newest photo dates, for Library > People sorting.
  AutoDisposeStreamProvider<List<PersonCollectionItem>> allWithStats() => _allWithStatsProvider;
}

final _peopleDb = driftProvider.select((db) => db.peopleDatabaseRepository);

final _byIdProvider = StreamProvider.autoDispose.family<Person?, String>(
  (ref, personId) => ref.watch(_peopleDb).watchPerson(personId).distinct(),
);

final _forAssetProvider = StreamProvider.autoDispose.family<List<Person>, String>(
  (ref, assetId) => ref.watch(_peopleDb).watchPeopleForAsset(assetId).distinct(const ListEquality<Person>().equals),
);

final _allProvider = StreamProvider.autoDispose<List<Person>>((ref) async* {
  final prefs = await ref.watch(UserMetadataStore.instance.preferences().future);

  yield* ref
      .watch(_peopleDb)
      .watchAll(minFaces: prefs?.minimumFaces ?? 3)
      .distinct(const ListEquality<Person>().equals);
});

final _allWithStatsProvider = StreamProvider.autoDispose<List<PersonCollectionItem>>((ref) async* {
  final prefs = await ref.watch(UserMetadataStore.instance.preferences().future);

  yield* ref.watch(_peopleDb).watchAllWithStats(minFaces: prefs?.minimumFaces ?? 3);
});

/// Local preview of a newly chosen featured photo, keyed by person id.
///
/// The server generates the cropped face thumbnail asynchronously, so avatars
/// show this asset until the app restarts and the person thumbnail is current.
final personFeaturedPreviewProvider = StateProvider<Map<String, String>>((ref) => const {});

class PersonMutations extends StoreMutations {
  const PersonMutations._(super.ref);

  /// Visible people that already have a name, including those below the face-count threshold.
  Future<List<Person>> visibleNamed() {
    return read(_peopleDb).getVisibleNamed();
  }

  /// People present on [assetId], read once from the local DB.
  Future<List<Person>> peopleOnAsset(String assetId) {
    return read(_peopleDb).getPeopleForAsset(assetId);
  }

  /// Visible face box for [personId] on [assetId], if the local DB has one.
  Future<FaceBox?> faceOnAsset({required String personId, required String assetId}) {
    return read(_peopleDb).getFaceForPersonOnAsset(personId: personId, assetId: assetId);
  }

  /// Update a person's name
  Future<int> updateName(String personId, String name) async {
    await read(personApiRepositoryProvider).update(personId, name: name);
    return read(_peopleDb).updateName(personId, name);
  }

  /// Update a person's birthday
  Future<int> updateBirthday(String personId, DateTime birthday) async {
    await read(personApiRepositoryProvider).update(personId, birthday: birthday);
    return read(_peopleDb).updateBirthday(personId, birthday);
  }

  /// Use [assetId] as the person's featured profile photo
  Future<Person> updateFeatureFace(String personId, String assetId) async {
    final remote = await read(personApiRepositoryProvider).update(personId, featureFaceAssetId: assetId);
    final cacheBust = DateTime.now();

    try {
      await read(_peopleDb).updateFeatureFace(personId, assetId: assetId, updatedAt: cacheBust);
    } catch (error) {
      // Server update already succeeded; sync will repair the local person row.
      dPrint(() => 'Failed to apply local featured photo: $error');
    }

    final current = read(personFeaturedPreviewProvider);
    read(personFeaturedPreviewProvider.notifier).state = {...current, personId: assetId};

    final local = await read(_peopleDb).get(personId);
    final name = (local != null && local.name.isNotEmpty) ? local.name : remote.name;
    return (local ?? remote).copyWith(name: name, updatedAt: cacheBust, birthDate: local?.birthDate ?? remote.birthDate);
  }

  /// Merge [sourceIds] into [targetId]
  Future<Person> merge({required String targetId, required List<String> sourceIds}) async {
    await read(personApiRepositoryProvider).merge([targetId, ...sourceIds]);

    Person target;
    try {
      target = await read(personApiRepositoryProvider).get(targetId);
    } catch (_) {
      target = await read(_peopleDb).get(targetId) ?? Person(id: targetId, name: '');
    }

    final localTarget = await read(_peopleDb).get(targetId);
    if (localTarget != null && target.name.isEmpty && localTarget.name.isNotEmpty) {
      target = localTarget.copyWith(
        birthDate: target.birthDate ?? localTarget.birthDate,
        updatedAt: target.updatedAt ?? localTarget.updatedAt,
      );
    } else if (target.id.isEmpty) {
      target = localTarget ?? Person(id: targetId, name: target.name);
    }

    try {
      await read(_peopleDb).applyMerge(target: target, sourceIds: sourceIds);
      return (await read(_peopleDb).get(targetId)) ?? target;
    } catch (error) {
      // Server merge already succeeded; sync will repair local people/faces.
      dPrint(() => 'Failed to apply local people merge: $error');
      return target;
    }
  }
}
