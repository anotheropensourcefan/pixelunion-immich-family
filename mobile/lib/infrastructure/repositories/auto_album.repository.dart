import 'dart:convert';

import 'package:immich_mobile/domain/models/store.model.dart';
import 'package:immich_mobile/entities/store.entity.dart';
import 'package:immich_mobile/models/auto_album/auto_album.model.dart';

abstract class AutoAlbumPersistence {
  Map<String, AutoAlbumRecord> load();

  Future<void> save(Map<String, AutoAlbumRecord> records);
}

class StoreAutoAlbumPersistence implements AutoAlbumPersistence {
  const StoreAutoAlbumPersistence();

  @override
  Map<String, AutoAlbumRecord> load() {
    final raw = Store.tryGet(StoreKey.autoAlbums);
    if (raw == null || raw.isEmpty) {
      return {};
    }

    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) {
        return {};
      }
      return {
        for (final entry in decoded.entries)
          entry.key as String: AutoAlbumRecord.fromJson(Map<String, dynamic>.from(entry.value as Map)),
      };
    } catch (_) {
      return {};
    }
  }

  @override
  Future<void> save(Map<String, AutoAlbumRecord> records) {
    return Store.put(
      StoreKey.autoAlbums,
      jsonEncode({for (final entry in records.entries) entry.key: entry.value.toJson()}),
    );
  }
}

class MemoryAutoAlbumPersistence implements AutoAlbumPersistence {
  Map<String, AutoAlbumRecord> records;

  MemoryAutoAlbumPersistence([Map<String, AutoAlbumRecord>? records]) : records = {...?records};

  @override
  Map<String, AutoAlbumRecord> load() => {...records};

  @override
  Future<void> save(Map<String, AutoAlbumRecord> next) async {
    records = {...next};
  }
}
