import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:immich_mobile/data/server/person.dart';
import 'package:openapi/api.dart';

void main() {
  test('encodes MergePersonDto as JSON ids', () {
    final dto = MergePersonDto(ids: ['11111111-1111-4111-8111-111111111111', '22222222-2222-4222-8222-222222222222']);

    expect(json.decode(json.encode(dto)), {
      'ids': ['11111111-1111-4111-8111-111111111111', '22222222-2222-4222-8222-222222222222'],
    });
  });

  test('deserializes a successful mergePeople response', () {
    const mergeJson =
        '[{"id":"11111111-1111-4111-8111-111111111111","success":true},{"id":"22222222-2222-4222-8222-222222222222","success":true}]';

    final decoded = ApiClient.fromJson(json.decode(mergeJson), 'List<BulkIdResponseDto>');
    final list = (decoded as List).cast<BulkIdResponseDto>();

    expect(list, hasLength(2));
    expect(list.every((result) => result.success), isTrue);
  });

  test('deserializes getPerson after merge without sharing arrays', () {
    const personJson =
        '{"id":"11111111-1111-4111-8111-111111111111","name":"Ada","birthDate":null,"thumbnailPath":"/path","isHidden":false,"updatedAt":"2026-01-01T00:00:00.000Z"}';

    final person = ApiClient.fromJson(json.decode(personJson), 'PersonResponseDto') as PersonResponseDto;

    expect(person.id, '11111111-1111-4111-8111-111111111111');
    expect(person.name, 'Ada');
    expect(person.updatedAt.orElse(null), isNotNull);
  });

  test('PersonApiRepository.merge accepts a successful HTTP merge response', () async {
    const targetId = '11111111-1111-4111-8111-111111111111';
    const sourceId = '22222222-2222-4222-8222-222222222222';
    final requests = <http.Request>[];
    final apiClient = ApiClient(basePath: 'https://demo.immich.app/api')
      ..client = MockClient((request) async {
        requests.add(request);
        if (request.method == 'POST' && request.url.path.endsWith('/people/merge')) {
          return http.Response(
            jsonEncode([
              {'id': targetId, 'success': true},
              {'id': sourceId, 'success': true},
            ]),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        return http.Response('not found', 404);
      });

    final merged = await PersonApiRepository(PeopleApi(apiClient)).merge([targetId, sourceId]);

    expect(merged, 2);
    expect(requests, hasLength(1));
    expect(json.decode(requests.single.body), {
      'ids': [targetId, sourceId],
    });
  });

  test('PersonApiRepository.merge treats HTTP 200 with an empty body as success', () async {
    const targetId = '11111111-1111-4111-8111-111111111111';
    const sourceId = '22222222-2222-4222-8222-222222222222';
    final apiClient = ApiClient(basePath: 'https://demo.immich.app/api')
      ..client = MockClient((request) async => http.Response('', 200));

    await expectLater(PersonApiRepository(PeopleApi(apiClient)).merge([targetId, sourceId]), completion(2));
  });

  test('PersonApiRepository.merge treats HTTP 200 with an unreadable body as success', () async {
    const targetId = '11111111-1111-4111-8111-111111111111';
    const sourceId = '22222222-2222-4222-8222-222222222222';
    final apiClient = ApiClient(basePath: 'https://demo.immich.app/api')
      ..client = MockClient((request) async => http.Response('not-json', 200));

    await expectLater(PersonApiRepository(PeopleApi(apiClient)).merge([targetId, sourceId]), completion(2));
  });

  test('PersonApiRepository.get parses a person after merge without sharing arrays', () async {
    const personId = '11111111-1111-4111-8111-111111111111';
    final apiClient = ApiClient(basePath: 'https://demo.immich.app/api')
      ..client = MockClient((request) async {
        return http.Response(
          jsonEncode({
            'id': personId,
            'name': 'Ada',
            'birthDate': null,
            'thumbnailPath': '/path',
            'isHidden': false,
            'updatedAt': '2026-01-01T00:00:00.000Z',
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      });

    final person = await PersonApiRepository(PeopleApi(apiClient)).get(personId);

    expect(person.id, personId);
    expect(person.name, 'Ada');
  });

  test('PersonApiRepository.get still returns the person when the body cannot be parsed', () async {
    const personId = '11111111-1111-4111-8111-111111111111';
    final apiClient = ApiClient(basePath: 'https://demo.immich.app/api')
      ..client = MockClient((request) async => http.Response('not-json', 200));

    final person = await PersonApiRepository(PeopleApi(apiClient)).get(personId);

    expect(person.id, personId);
  });

  test('PersonApiRepository.merge still fails when the server rejects the merge', () async {
    const targetId = '11111111-1111-4111-8111-111111111111';
    const sourceId = '22222222-2222-4222-8222-222222222222';
    final apiClient = ApiClient(basePath: 'https://demo.immich.app/api')
      ..client = MockClient(
        (request) async => http.Response('{"message":"Cannot merge a person into themselves"}', 400),
      );

    await expectLater(
      PersonApiRepository(PeopleApi(apiClient)).merge([targetId, sourceId]),
      throwsA(isA<ApiException>().having((error) => error.code, 'code', 400)),
    );
  });
}
