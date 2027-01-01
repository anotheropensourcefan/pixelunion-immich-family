import 'package:immich_mobile/domain/filename_date/filename_date_pattern.dart';
import 'package:immich_mobile/extensions/duration_extensions.dart';
import 'package:intl/intl.dart';

String formatImmichDateTime(DateTime dateTime) {
  final local = dateTime.toLocal();
  final formatted = DateFormat("yyyy-MM-dd'T'HH:mm:ss", 'en').format(local);
  return formatted + local.timeZoneOffset.formatAsOffset();
}

List<FilenameDateApplyItem> collectAcceptedFilenameDateUpdates(List<FilenameDatePatternGroup> groups) {
  return collectPendingFilenameDateUpdates(
    groups.where((group) => group.decision == FilenameDatePatternDecision.accepted).toList(),
  );
}

List<FilenameDateApplyItem> collectPendingFilenameDateUpdates(List<FilenameDatePatternGroup> groups) {
  final chosen = <String, FilenameDateCandidate>{};
  final conflicted = <String>{};

  for (final group in groups) {
    if (group.decision == FilenameDatePatternDecision.rejected) {
      continue;
    }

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

List<FilenameDateApplyItem> collectCandidateFilenameDateUpdates(
  Iterable<FilenameDateCandidate> candidates, {
  DateTime? override,
}) {
  return [
    for (final candidate in candidates)
      if (candidate.needsReview || override != null)
        FilenameDateApplyItem(
          assetId: candidate.asset.id,
          isRemote: candidate.asset.isRemote,
          dateTime: formatImmichDateTime(override ?? candidate.proposedAt),
        ),
  ];
}

Map<String, List<String>> groupRemoteFilenameDateUpdates(List<FilenameDateApplyItem> items) {
  final grouped = <String, List<String>>{};
  for (final item in items.where((item) => item.isRemote)) {
    (grouped[item.dateTime] ??= <String>[]).add(item.assetId);
  }
  return grouped;
}
