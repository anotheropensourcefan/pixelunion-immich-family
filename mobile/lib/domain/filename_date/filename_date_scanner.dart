import 'package:immich_mobile/domain/filename_date/filename_date_parser.dart';
import 'package:immich_mobile/domain/filename_date/filename_date_pattern.dart';
import 'package:immich_mobile/domain/filename_date/filename_date_review.dart';

FilenameDateScanResult scanFilenameDates(List<FilenameDateAsset> assets, List<FilenameDatePattern> patterns) {
  final grouped = {for (final pattern in patterns) pattern.id: <FilenameDateCandidate>[]};
  final unmatched = <FilenameDateAsset>[];

  for (final asset in assets) {
    final matches = matchAllFilenameDates(asset.name, patterns);
    if (matches.isEmpty) {
      unmatched.add(asset);
      continue;
    }

    for (final match in matches) {
      grouped[match.pattern.id]!.add(
        FilenameDateCandidate(
          asset: asset,
          match: match,
          proposedAt: proposeFilenameDateTime(match, filenameDateClockSource(asset)),
        ),
      );
    }
  }

  final groups = patterns
      .where((pattern) => grouped[pattern.id]!.isNotEmpty)
      .map((pattern) => FilenameDatePatternGroup(pattern: pattern, candidates: grouped[pattern.id]!))
      .toList(growable: false);

  return FilenameDateScanResult(groups: groups, unmatched: unmatched);
}
