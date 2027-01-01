import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:immich_mobile/domain/models/pixelunion_family_release.model.dart';
import 'package:immich_mobile/infrastructure/repositories/pixelunion_family_release.repository.dart';

final pixelUnionFamilyReleaseRepositoryProvider = Provider<PixelUnionFamilyReleaseRepository>(
  (ref) => PixelUnionFamilyReleaseRepository(),
);

final pixelUnionFamilyLatestReleaseProvider = FutureProvider.autoDispose<PixelUnionFamilyRelease?>((ref) {
  return ref.watch(pixelUnionFamilyReleaseRepositoryProvider).fetchLatestRelease();
});
