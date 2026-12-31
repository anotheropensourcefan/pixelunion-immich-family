import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:immich_mobile/data/server/person.dart';
import 'package:openapi/api.dart';

void main() {
  const personId = '11111111-1111-4111-8111-111111111111';
  const assetId = '22222222-2222-4222-8222-222222222222';

  Map<String, dynamic> personJson({String name = 'Ada'}) => {
    'id': personId,
    'name': name,
    'birthDate': null,
    'thumbnailPath': '/thumbs/ada.jpg',
    'isHidden': false,
    'updatedAt': '2026-01-01T00:00:00.000Z',
  };

  test('encodes featureFaceAssetId on PersonUpdateDto', () {
    final dto = PersonUpdateDto(featureFaceAssetId: Optional.present(assetId));

    expect(json.decode(json.encode(dto)), {'featureFaceAssetId': assetId});
  });

  test('PersonApiRepository.update sends featureFaceAssetId and parses the person', () async {
    final requests = <http.Request>[];
    final apiClient = ApiClient(basePath: 'https://demo.immich.app/api')
      ..client = MockClient((request) async {
        requests.add(request);
        return http.Response(jsonEncode(personJson()), 200, headers: {'content-type': 'application/json'});
      });

    final person = await PersonApiRepository(PeopleApi(apiClient)).update(personId, featureFaceAssetId: assetId);

    expect(person.id, personId);
    expect(person.name, 'Ada');
    expect(requests, hasLength(1));
    expect(requests.single.method, 'PUT');
    expect(json.decode(requests.single.body), {'featureFaceAssetId': assetId});
  });

  test('PersonApiRepository.update treats HTTP 200 with an unreadable body as success', () async {
    var calls = 0;
    final apiClient = ApiClient(basePath: 'https://demo.immich.app/api')
      ..client = MockClient((request) async {
        calls += 1;
        if (request.method == 'PUT') {
          return http.Response('not-json', 200);
        }
        return http.Response(jsonEncode(personJson()), 200, headers: {'content-type': 'application/json'});
      });

    final person = await PersonApiRepository(PeopleApi(apiClient)).update(personId, featureFaceAssetId: assetId);

    expect(person.id, personId);
    expect(person.name, 'Ada');
    expect(calls, 2);
  });

  test('PersonApiRepository.update still fails when the server rejects the featured photo', () async {
    final apiClient = ApiClient(basePath: 'https://demo.immich.app/api')
      ..client = MockClient(
        (request) async => http.Response('{"message":"Invalid assetId for feature face or asset is offline"}', 400),
      );

    await expectLater(
      PersonApiRepository(PeopleApi(apiClient)).update(personId, featureFaceAssetId: assetId),
      throwsA(isA<ApiException>().having((error) => error.code, 'code', 400)),
    );
  });
}
