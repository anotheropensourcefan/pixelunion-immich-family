import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:immich_mobile/data/db/main/database.dart';
import 'package:immich_mobile/domain/filename_date/filename_date_apply.dart';
import 'package:immich_mobile/domain/filename_date/filename_date_parser.dart';
import 'package:immich_mobile/domain/filename_date/filename_date_pattern.dart';
import 'package:immich_mobile/domain/filename_date/filename_date_scanner.dart';
import 'package:immich_mobile/domain/models/asset/base_asset.model.dart';
import 'package:immich_mobile/domain/models/store.model.dart';
import 'package:immich_mobile/domain/services/asset.service.dart';
import 'package:immich_mobile/entities/store.entity.dart';

class FilenameDateRepairService {
  final Drift _db;
  final AssetService _assetService;

  const FilenameDateRepairService(this._db, this._assetService);

  List<FilenameDatePattern> loadPatterns() {
    final custom = _loadCustomPatterns();
    final overriddenIds = custom.map((pattern) => pattern.id).toSet();
    return [...builtinFilenameDatePatterns.where((pattern) => !overriddenIds.contains(pattern.id)), ...custom];
  }

  Future<void> saveCustomPatterns(List<FilenameDatePattern> patterns) {
    final custom = patterns.where((pattern) => !pattern.builtin).toList(growable: false);
    return Store.put(
      StoreKey.filenameDateCustomPatterns,
      jsonEncode(custom.map((pattern) => {'id': pattern.id, 'label': pattern.label, 'regex': pattern.regex}).toList()),
    );
  }

  Future<FilenameDateScanResult> scan(String userId, {List<FilenameDatePattern>? patterns}) async {
    final assets = await loadOwnedAssets(userId);
    return scanFilenameDates(assets, patterns ?? loadPatterns());
  }

  Future<List<FilenameDateAsset>> loadOwnedAssets(String userId) async {
    final remoteRows =
        await (_db.remoteAssetEntity.select()..where((row) => row.ownerId.equals(userId) & row.deletedAt.isNull()))
            .get();

    final uploadedChecksums = remoteRows.map((row) => row.checksum).toSet();
    final exifByAssetId = {for (final row in await _db.remoteExifEntity.select().get()) row.assetId: row};
    final assets = remoteRows.map((row) {
      final exif = exifByAssetId[row.id];
      return FilenameDateAsset(
        id: row.id,
        name: row.name,
        createdAt: row.createdAt,
        localDateTime: row.localDateTime,
        dateTimeOriginal: exif?.dateTimeOriginal,
        timeZone: exif?.timeZone,
        isRemote: true,
      );
    }).toList();

    final localRows = await _db.localAssetEntity.select().get();
    for (final row in localRows) {
      if (row.checksum != null && uploadedChecksums.contains(row.checksum)) {
        continue;
      }
      assets.add(FilenameDateAsset(id: row.id, name: row.name, createdAt: row.createdAt, isRemote: false));
    }

    return assets;
  }

  Future<List<BaseAsset>> loadPreviewAssets(List<FilenameDateAsset> assets) async {
    final preview = <BaseAsset>[];
    for (final asset in assets) {
      if (asset.isRemote) {
        final remote = await _db.remoteAssetRepository.get(asset.id);
        if (remote != null) {
          preview.add(remote);
        }
        continue;
      }

      final local = await _db.localAssetRepository.getById(asset.id);
      if (local != null) {
        preview.add(local);
      }
    }
    return preview;
  }

  Future<int> apply(List<FilenameDatePatternGroup> groups) async {
    final updates = collectAcceptedFilenameDateUpdates(groups);
    final remoteGroups = groupRemoteFilenameDateUpdates(updates);

    for (final entry in remoteGroups.entries) {
      for (final chunk in _chunks(entry.value, 100)) {
        await _assetService.update(chunk, dateTime: .some(entry.key));
      }
    }

    for (final item in updates.where((item) => !item.isRemote)) {
      await _db.localAssetRepository.updateCreatedAt(item.assetId, DateTime.parse(item.dateTime));
    }

    return updates.length;
  }

  List<FilenameDatePattern> _loadCustomPatterns() {
    final raw = Store.tryGet(StoreKey.filenameDateCustomPatterns);
    if (raw == null || raw.isEmpty) {
      return const [];
    }

    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) {
        return const [];
      }

      return decoded
          .whereType<Map>()
          .map((item) {
            final id = item['id']?.toString();
            final regex = item['regex']?.toString();
            final label = item['label']?.toString() ?? regex;
            if (id == null || regex == null || regex.isEmpty) {
              return null;
            }
            return FilenameDatePattern(id: id, label: label ?? regex, regex: regex, builtin: false);
          })
          .nonNulls
          .toList(growable: false);
    } on FormatException {
      return const [];
    }
  }

  Iterable<List<T>> _chunks<T>(List<T> items, int size) sync* {
    for (var i = 0; i < items.length; i += size) {
      yield items.sublist(i, i + size > items.length ? items.length : i + size);
    }
  }
}
