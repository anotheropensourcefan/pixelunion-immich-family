import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:immich_mobile/constants/constants.dart';
import 'package:immich_mobile/domain/models/pixelunion_family_release.model.dart';

class PixelUnionFamilyReleaseRepository {
  PixelUnionFamilyReleaseRepository({http.Client? httpClient}) : _httpClient = httpClient;

  final http.Client? _httpClient;

  static const _headers = {
    'Accept': 'application/vnd.github+json',
    'X-GitHub-Api-Version': '2022-11-28',
    'User-Agent': 'PixelUnion-Family',
  };

  Future<PixelUnionFamilyRelease?> fetchLatestRelease() async {
    final ownsClient = _httpClient == null;
    final client = _httpClient ?? http.Client();
    try {
      final latest = await client.get(Uri.parse(kPixelUnionFamilyLatestReleaseApi), headers: _headers);
      if (latest.statusCode == 200) {
        return _parseRelease(latest.body);
      }
      if (latest.statusCode != 404) {
        throw PixelUnionFamilyReleaseException(latest.statusCode);
      }

      final listed = await client.get(Uri.parse(kPixelUnionFamilyReleasesApi), headers: _headers);
      if (listed.statusCode != 200) {
        throw PixelUnionFamilyReleaseException(listed.statusCode);
      }

      final decoded = jsonDecode(listed.body);
      if (decoded is! List) {
        throw const PixelUnionFamilyReleaseException(0);
      }

      for (final item in decoded) {
        final releaseJson = _asJsonMap(item);
        if (releaseJson == null || releaseJson['draft'] == true) {
          continue;
        }
        return PixelUnionFamilyRelease.fromJson(releaseJson);
      }
      return null;
    } finally {
      if (ownsClient) {
        client.close();
      }
    }
  }

  PixelUnionFamilyRelease _parseRelease(String body) {
    final decoded = _asJsonMap(jsonDecode(body));
    if (decoded == null) {
      throw const PixelUnionFamilyReleaseException(0);
    }
    return PixelUnionFamilyRelease.fromJson(decoded);
  }

  Map<String, dynamic>? _asJsonMap(Object? value) {
    if (value is Map<String, dynamic>) {
      return value;
    }
    if (value is Map) {
      return value.map((key, item) => MapEntry(key.toString(), item));
    }
    return null;
  }
}

class PixelUnionFamilyReleaseException implements Exception {
  const PixelUnionFamilyReleaseException(this.statusCode);

  final int statusCode;

  @override
  String toString() => 'PixelUnionFamilyReleaseException($statusCode)';
}
