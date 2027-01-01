import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:immich_mobile/domain/filename_date/filename_date_pattern.dart';
import 'package:immich_mobile/domain/services/filename_date_repair.service.dart';
import 'package:immich_mobile/providers/infrastructure/asset.provider.dart';
import 'package:immich_mobile/providers/infrastructure/db.provider.dart';
import 'package:immich_mobile/services/action.service.dart';

final filenameDateRepairServiceProvider = Provider((ref) {
  return FilenameDateRepairService(
    ref.watch(driftProvider),
    ref.watch(assetServiceProvider),
    ref.watch(actionServiceProvider),
  );
});

class FilenameDateRepairState {
  final FilenameDateScanResult? scan;
  final bool loading;
  final bool datesToFixOnly;
  final bool includeArchive;
  final bool includeLocked;

  const FilenameDateRepairState({
    this.scan,
    this.loading = false,
    this.datesToFixOnly = true,
    this.includeArchive = false,
    this.includeLocked = false,
  });

  FilenameDateRepairState copyWith({
    FilenameDateScanResult? scan,
    bool? loading,
    bool? datesToFixOnly,
    bool? includeArchive,
    bool? includeLocked,
  }) {
    return FilenameDateRepairState(
      scan: scan ?? this.scan,
      loading: loading ?? this.loading,
      datesToFixOnly: datesToFixOnly ?? this.datesToFixOnly,
      includeArchive: includeArchive ?? this.includeArchive,
      includeLocked: includeLocked ?? this.includeLocked,
    );
  }
}

class FilenameDateRepairNotifier extends Notifier<FilenameDateRepairState> {
  @override
  FilenameDateRepairState build() => const FilenameDateRepairState(loading: true);

  FilenameDateRepairService get _service => ref.read(filenameDateRepairServiceProvider);

  Future<void> scan(String userId) async {
    state = state.copyWith(loading: true);
    try {
      final result = await _service.scan(
        userId,
        includeArchive: state.includeArchive,
        includeLocked: state.includeLocked,
      );
      state = state.copyWith(scan: result, loading: false);
    } catch (_) {
      state = state.copyWith(loading: false);
      rethrow;
    }
  }

  void setDatesToFixOnly(bool value) {
    state = state.copyWith(datesToFixOnly: value);
  }

  Future<void> setIncludeArchive(String userId, bool value) async {
    state = state.copyWith(includeArchive: value);
    await scan(userId);
  }

  FilenameDatePatternGroup? groupById(String patternId) {
    final groups = state.scan?.groups ?? const <FilenameDatePatternGroup>[];
    for (final group in groups) {
      if (group.pattern.id == patternId) {
        return group;
      }
    }
    return null;
  }
}

final filenameDateRepairProvider = NotifierProvider<FilenameDateRepairNotifier, FilenameDateRepairState>(
  FilenameDateRepairNotifier.new,
);
