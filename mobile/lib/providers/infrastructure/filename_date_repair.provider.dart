import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:immich_mobile/domain/services/filename_date_repair.service.dart';
import 'package:immich_mobile/providers/infrastructure/asset.provider.dart';
import 'package:immich_mobile/providers/infrastructure/db.provider.dart';

final filenameDateRepairServiceProvider = Provider((ref) {
  return FilenameDateRepairService(ref.watch(driftProvider), ref.watch(assetServiceProvider));
});
