import 'dart:convert';

import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:immich_mobile/data/server/api_repository.dart';
import 'package:immich_mobile/domain/models/person.model.dart';
import 'package:immich_mobile/providers/api.provider.dart';
import 'package:http/http.dart' as http;
import 'package:openapi/api.dart';

final personApiRepositoryProvider = Provider((ref) => PersonApiRepository(ref.watch(apiServiceProvider).peopleApi));

class PersonApiRepository extends ApiRepository {
  final PeopleApi _api;

  const PersonApiRepository(this._api);

  Future<Person> get(String id) async {
    final response = await _api.getPersonWithHttpInfo(id);
    if (response.statusCode >= 400) {
      throw ApiException(response.statusCode, response.body);
    }

    // PixelUnion can omit generated DTO fields after a merge. A 2xx still means
    // the person exists, so parse failures must not become a UI error.
    final parsed = _parsePerson(response);
    if (parsed != null) {
      return parsed;
    }

    return Person(id: id, name: '', updatedAt: DateTime.now());
  }

  Future<Person> update(String id, {String? name, DateTime? birthday, String? featureFaceAssetId}) async {
    final birthdayUtc = birthday == null ? null : DateTime.utc(birthday.year, birthday.month, birthday.day);
    final dto = PersonUpdateDto(
      name: name == null ? const Optional.absent() : Optional.present(name),
      birthDate: birthdayUtc == null ? const Optional.absent() : Optional.present(birthdayUtc),
      featureFaceAssetId: featureFaceAssetId == null ? const Optional.absent() : Optional.present(featureFaceAssetId),
    );

    final response = await _api.updatePersonWithHttpInfo(id, dto);
    if (response.statusCode >= 400) {
      throw ApiException(response.statusCode, response.body);
    }

    // A 2xx means the server already applied the update. Parse failures must not
    // surface as a UI error after the featured photo was saved.
    final parsed = _parsePerson(response);
    if (parsed != null) {
      return parsed;
    }

    try {
      return await get(id);
    } catch (_) {
      return Person(id: id, name: name ?? '', birthDate: birthday, updatedAt: DateTime.now());
    }
  }

  /// Merge [ids] into the first person. Returns the number of successful merge results.
  ///
  /// A 2xx response means the server already applied the merge. Missing or unexpected
  /// bodies still count as success so the UI does not report a failure after the fact.
  Future<int> merge(List<String> ids) async {
    final http.Response response;
    try {
      response = await _api.mergePeopleWithHttpInfo(MergePersonDto(ids: ids));
    } on ApiException catch (error) {
      // A 2xx means the server already merged. A generated-client parse error
      // must not surface as "Error occurred" after the merge succeeded.
      if (error.code >= 200 && error.code < 300) {
        return ids.length;
      }
      rethrow;
    }

    if (response.statusCode >= 400) {
      throw ApiException(response.statusCode, response.body);
    }

    try {
      final body = response.bodyBytes.isNotEmpty ? utf8.decode(response.bodyBytes) : response.body;
      if (body.trim().isEmpty) {
        return ids.length;
      }

      final decoded = json.decode(body);
      if (decoded is! List) {
        return ids.length;
      }

      var successes = 0;
      for (final row in decoded) {
        if (row is Map && row['success'] == true) {
          successes += 1;
        }
      }

      if (decoded.isNotEmpty && successes == 0) {
        throw ApiException(response.statusCode, body);
      }

      return successes == 0 ? ids.length : successes;
    } on ApiException {
      rethrow;
    } catch (_) {
      return ids.length;
    }
  }

  static Person? _parsePerson(http.Response response) {
    try {
      final body = response.bodyBytes.isNotEmpty ? utf8.decode(response.bodyBytes) : response.body;
      if (body.trim().isEmpty) {
        return null;
      }

      final decoded = json.decode(body);
      if (decoded is Map) {
        final id = decoded['id'];
        if (id is String && id.isNotEmpty) {
          DateTime? birthDate;
          final rawBirthDate = decoded['birthDate'];
          if (rawBirthDate is String && rawBirthDate.isNotEmpty) {
            birthDate = DateTime.tryParse(rawBirthDate);
          }

          DateTime? updatedAt;
          final rawUpdatedAt = decoded['updatedAt'];
          if (rawUpdatedAt is String && rawUpdatedAt.isNotEmpty) {
            updatedAt = DateTime.tryParse(rawUpdatedAt);
          }

          return Person(
            id: id,
            name: decoded['name'] is String ? decoded['name'] as String : '',
            birthDate: birthDate,
            updatedAt: updatedAt,
          );
        }
      }

      final dto = ApiClient.fromJson(decoded, 'PersonResponseDto');
      if (dto is PersonResponseDto) {
        return _toPerson(dto);
      }
    } catch (_) {
      return null;
    }

    return null;
  }

  static Person _toPerson(PersonResponseDto dto) =>
      .new(birthDate: dto.birthDate, id: dto.id, name: dto.name, updatedAt: dto.updatedAt.orElse(null));
}
