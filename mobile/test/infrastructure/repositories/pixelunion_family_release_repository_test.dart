import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:immich_mobile/constants/constants.dart';
import 'package:immich_mobile/infrastructure/repositories/pixelunion_family_release.repository.dart';

void main() {
  const releaseJson = {
    'tag_name': 'v3.4.3-pu4-f7',
    'name': 'PixelUnion Family f7',
    'body': 'Fixes photo loading and adds family settings.',
    'html_url': 'https://github.com/anotheropensourcefan/pixelunion-immich-family/releases/tag/v3.4.3-pu4-f7',
    'published_at': '2027-01-01T12:00:00Z',
    'draft': false,
    'prerelease': false,
  };

  test('returns the latest GitHub release', () async {
    final requests = <Uri>[];
    final repository = PixelUnionFamilyReleaseRepository(
      httpClient: MockClient((request) async {
        requests.add(request.url);
        expect(request.headers['accept'] ?? request.headers['Accept'], 'application/vnd.github+json');
        return http.Response(jsonEncode(releaseJson), 200);
      }),
    );

    final release = await repository.fetchLatestRelease();

    expect(requests, [Uri.parse(kPixelUnionFamilyLatestReleaseApi)]);
    expect(release, isNotNull);
    expect(release!.tagName, 'v3.4.3-pu4-f7');
    expect(release.title, 'PixelUnion Family f7');
    expect(release.body, 'Fixes photo loading and adds family settings.');
    expect(release.htmlUrl, releaseJson['html_url']);
  });

  test('returns null when GitHub has no published release', () async {
    final requests = <Uri>[];
    final repository = PixelUnionFamilyReleaseRepository(
      httpClient: MockClient((request) async {
        requests.add(request.url);
        if (request.url.toString() == kPixelUnionFamilyLatestReleaseApi) {
          return http.Response('{"message":"Not Found"}', 404);
        }
        return http.Response('[]', 200);
      }),
    );

    final release = await repository.fetchLatestRelease();

    expect(requests, [Uri.parse(kPixelUnionFamilyLatestReleaseApi), Uri.parse(kPixelUnionFamilyReleasesApi)]);
    expect(release, isNull);
  });

  test('falls back to the releases list when latest is missing', () async {
    final repository = PixelUnionFamilyReleaseRepository(
      httpClient: MockClient((request) async {
        if (request.url.toString() == kPixelUnionFamilyLatestReleaseApi) {
          return http.Response('{"message":"Not Found"}', 404);
        }
        return http.Response(
          jsonEncode([
            {'draft': true, 'tag_name': 'draft'},
            releaseJson,
          ]),
          200,
        );
      }),
    );

    final release = await repository.fetchLatestRelease();

    expect(release?.tagName, 'v3.4.3-pu4-f7');
  });

  test('throws when GitHub returns an unexpected status', () async {
    final repository = PixelUnionFamilyReleaseRepository(
      httpClient: MockClient((_) async => http.Response('nope', 500)),
    );

    expect(repository.fetchLatestRelease(), throwsA(isA<PixelUnionFamilyReleaseException>()));
  });
}
