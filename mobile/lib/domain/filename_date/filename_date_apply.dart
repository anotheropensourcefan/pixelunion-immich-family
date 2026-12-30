import 'package:immich_mobile/domain/filename_date/filename_date_pattern.dart';
import 'package:immich_mobile/extensions/duration_extensions.dart';
import 'package:intl/intl.dart';

String formatImmichDateTime(DateTime dateTime) {
  final local = dateTime.toLocal();
  final formatted = DateFormat("yyyy-MM-dd'T'HH:mm:ss", 'en').format(local);
  return formatted + local.timeZoneOffset.formatAsOffset();
}

List<FilenameDateApplyItem> collectAcceptedFilenameDateUpdates(List<FilenameDatePatternGroup> groups) {
  final accepted = groups.where((group) => group.decision == FilenameDatePatternDecision.accepted);
  final chosen = <String, FilenameDateCandidate>{};
  final conflicted = <String>{};

  for (final group in accepted) {
    for (final candidate in group.pendingCandidates) {
      if (conflicted.contains(candidate.asset.id)) {
        continue;
      }

      final existing = chosen[candidate.asset.id];
      if (existing == null) {
        chosen[candidate.asset.id] = candidate;
        continue;
      }

      if (formatImmichDateTime(existing.proposedAt) != formatImmichDateTime(candidate.proposedAt)) {
        chosen.remove(candidate.asset.id);
        conflicted.add(candidate.asset.id);
      }
    }
  }

  return chosen.values
      .map(
        (candidate) => FilenameDateApplyItem(
          assetId: candidate.asset.id,
          isRemote: candidate.asset.isRemote,
          dateTime: formatImmichDateTime(candidate.proposedAt),
        ),
      )
      .toList(growable: false);
}

Map<String, List<String>> groupRemoteFilenameDateUpdates(List<FilenameDateApplyItem> items) {
  final grouped = <String, List<String>>{};
  for (final item in items.where((item) => item.isRemote)) {
    (grouped[item.dateTime] ??= <String>[]).add(item.assetId);
  }
  return grouped;
}
