import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:immich_mobile/data/db/main/database.dart';
import 'package:immich_mobile/domain/filename_date/filename_date_apply.dart';
import 'package:immich_mobile/domain/filename_date/filename_date_description.dart';
import 'package:immich_mobile/domain/filename_date/filename_date_parser.dart';
import 'package:immich_mobile/domain/filename_date/filename_date_pattern.dart';
import 'package:immich_mobile/domain/filename_date/filename_date_scanner.dart';
import 'package:immich_mobile/domain/filename_date/filename_date_tokens.dart';
import 'package:immich_mobile/domain/models/asset/base_asset.model.dart';
import 'package:immich_mobile/domain/models/store.model.dart';
import 'package:immich_mobile/domain/services/asset.service.dart';
import 'package:immich_mobile/entities/store.entity.dart';
import 'package:immich_mobile/infrastructure/repositories/settings.repository.dart';
import 'package:immich_mobile/services/action.service.dart';

class FilenameDateRepairService {
  final Drift _db;
  final AssetService _assetService;
  final ActionService _actionService;

  const FilenameDateRepairService(this._db, this._assetService, this._actionService);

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

  FilenameDateReviewDecisions loadDecisions() {
    final raw = Store.tryGet(StoreKey.filenameDateReviewDecisions);
    if (raw == null || raw.isEmpty) {
      return const FilenameDateReviewDecisions();
    }

    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) {
        return const FilenameDateReviewDecisions();
      }
      return FilenameDateReviewDecisions.fromJson(Map<String, dynamic>.from(decoded));
    } catch (_) {
      return const FilenameDateReviewDecisions();
    }
  }

  Future<void> saveDecisions(FilenameDateReviewDecisions decisions) {
    return Store.put(StoreKey.filenameDateReviewDecisions, jsonEncode(decisions.toJson()));
  }

  String? loadDescriptionPattern() {
    try {
      final fromSettings = SettingsRepository.instance.appConfig.filenameDate.descriptionPattern.trim();
      if (fromSettings.isNotEmpty) {
        return fromSettings;
      }
    } catch (_) {
      // Settings may be unavailable in unit tests, or the saved pattern may fail to read.
    }

    final raw = Store.tryGet(StoreKey.filenameDateDescriptionPattern);
    if (raw == null || raw.trim().isEmpty) {
      return null;
    }
    return raw;
  }

  Future<void> saveDescriptionPattern(String? pattern) async {
    final value = pattern?.trim() ?? '';
    try {
      await SettingsRepository.instance.write(.filenameDateDescriptionPattern, value);
    } on StateError {
      // Settings may be unavailable in unit tests.
    }

    if (value.isEmpty) {
      await Store.delete(StoreKey.filenameDateDescriptionPattern);
      return;
    }
    await Store.put(StoreKey.filenameDateDescriptionPattern, value);
  }

  Future<FilenameDateScanResult> scan(
    String userId, {
    List<FilenameDatePattern>? patterns,
    bool includeArchive = false,
    bool includeLocked = false,
  }) async {
    await persistMigratedCustomPatterns();
    final assets = await loadOwnedAssets(userId, includeArchive: includeArchive, includeLocked: includeLocked);
    return scanFilenameDates(
      assets,
      patterns ?? loadPatterns(),
      decisions: loadDecisions(),
      descriptionPattern: loadDescriptionPattern(),
    );
  }

  Future<List<FilenameDateAsset>> loadOwnedAssets(
    String userId, {
    bool includeArchive = false,
    bool includeLocked = false,
  }) async {
    final remoteRows =
        await (_db.remoteAssetEntity.select()..where((row) {
              var visibility = row.visibility.equalsValue(AssetVisibility.timeline);
              if (includeArchive) {
                visibility = visibility | row.visibility.equalsValue(AssetVisibility.archive);
              }
              if (includeLocked) {
                visibility = visibility | row.visibility.equalsValue(AssetVisibility.locked);
              }
              return row.ownerId.equals(userId) & row.deletedAt.isNull() & visibility;
            }))
            .get();

    final uploadedChecksums = remoteRows.map((row) => row.checksum).toSet();
    final exifByAssetId = {for (final row in await _db.remoteExifEntity.select().get()) row.assetId: row};
    final albumRows = await _db.remoteAlbumAssetEntity.select().get();
    final albumsByAssetId = <String, List<String>>{};
    for (final row in albumRows) {
      (albumsByAssetId[row.assetId] ??= <String>[]).add(row.albumId);
    }

    final assets = remoteRows.map((row) {
      final exif = exifByAssetId[row.id];
      return FilenameDateAsset(
        id: row.id,
        name: row.name,
        createdAt: row.createdAt,
        localDateTime: row.localDateTime,
        dateTimeOriginal: exif?.dateTimeOriginal,
        timeZone: exif?.timeZone,
        description: exif?.description,
        isRemote: true,
        isFavorite: row.isFavorite,
        type: row.type,
        visibility: row.visibility,
        albumIds: albumsByAssetId[row.id] ?? const [],
      );
    }).toList();

    final localRows = await _db.localAssetEntity.select().get();
    for (final row in localRows) {
      if (row.checksum != null && uploadedChecksums.contains(row.checksum)) {
        continue;
      }
      assets.add(
        FilenameDateAsset(
          id: row.id,
          name: row.name,
          createdAt: row.createdAt,
          isRemote: false,
          isFavorite: row.isFavorite,
          type: row.type,
        ),
      );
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

  Future<int> apply(List<FilenameDatePatternGroup> groups) {
    return applyItems(collectPendingFilenameDateUpdates(groups));
  }

  Future<int> applyCandidates(Iterable<FilenameDateCandidate> candidates, {DateTime? override}) {
    return applyItems(collectCandidateFilenameDateUpdates(candidates, override: override));
  }

  Future<int> applyItems(List<FilenameDateApplyItem> updates) async {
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

  Future<void> keepCurrent(Iterable<FilenameDateAsset> assets) async {
    final decisions = loadDecisions();
    await saveDecisions(
      decisions.copyWith(keptCurrentKeys: {...decisions.keptCurrentKeys, ...assets.map((asset) => asset.key)}),
    );
  }

  Future<void> rejectPattern(String patternId) async {
    final decisions = loadDecisions();
    await saveDecisions(decisions.copyWith(rejectedPatternIds: {...decisions.rejectedPatternIds, patternId}));
  }

  Future<void> saveDayMonthPreference(String preference) async {
    final decisions = loadDecisions();
    await saveDecisions(decisions.copyWith(dayMonthPreference: preference));
  }

  Future<void> applyUnmatchedDate({
    required FilenameDateAsset asset,
    required DateTime dateTime,
    required String descriptionPattern,
  }) async {
    final formatted = formatImmichDateTime(dateTime);
    await applyItems([FilenameDateApplyItem(assetId: asset.id, isRemote: asset.isRemote, dateTime: formatted)]);

    if (asset.isRemote) {
      final line = formatFilenameDateDescription(descriptionPattern, dateTime, asset.name);
      final next = prependFilenameDateDescription(line, asset.description);
      await _actionService.updateDescription(asset.id, next);
      return;
    }

    final decisions = loadDecisions();
    await saveDecisions(decisions.copyWith(handledLocalIds: {...decisions.handledLocalIds, asset.id}));
  }

  Future<void> persistMigratedCustomPatterns() async {
    final raw = Store.tryGet(StoreKey.filenameDateCustomPatterns);
    if (raw == null || raw.isEmpty) {
      return;
    }
    final loaded = _decodeCustomPatterns(raw, migrate: false);
    final migrated = [for (final pattern in loaded) _migrateCustomPattern(pattern)];
    final changed = loaded.length != migrated.length ||
        loaded.asMap().entries.any((entry) {
          final next = migrated[entry.key];
          return entry.value.label != next.label || entry.value.regex != next.regex;
        });
    if (changed) {
      await saveCustomPatterns(migrated);
    }
  }

  List<FilenameDatePattern> _loadCustomPatterns() {
    final raw = Store.tryGet(StoreKey.filenameDateCustomPatterns);
    if (raw == null || raw.isEmpty) {
      return const [];
    }
    return _decodeCustomPatterns(raw, migrate: true);
  }

  List<FilenameDatePattern> _decodeCustomPatterns(String raw, {required bool migrate}) {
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
            final pattern = FilenameDatePattern(id: id, label: label ?? regex, regex: regex, builtin: false);
            return migrate ? _migrateCustomPattern(pattern) : pattern;
          })
          .nonNulls
          .toList(growable: false);
    } catch (_) {
      return const [];
    }
  }

  FilenameDatePattern _migrateCustomPattern(FilenameDatePattern pattern) {
    final migrated = migrateFilenameDateStoredPattern(label: pattern.label, regex: pattern.regex);
    return pattern.copyWith(label: migrated.label, regex: migrated.regex, builtin: false);
  }

  Iterable<List<T>> _chunks<T>(List<T> items, int size) sync* {
    for (var i = 0; i < items.length; i += size) {
      yield items.sublist(i, i + size > items.length ? items.length : i + size);
    }
  }
}
