import 'package:immich_mobile/domain/filename_date/filename_date_description.dart';
import 'package:immich_mobile/domain/filename_date/filename_date_parser.dart';
import 'package:immich_mobile/domain/filename_date/filename_date_pattern.dart';
import 'package:immich_mobile/domain/filename_date/filename_date_review.dart';

FilenameDateScanResult scanFilenameDates(
  List<FilenameDateAsset> assets,
  List<FilenameDatePattern> patterns, {
  FilenameDateReviewDecisions decisions = const FilenameDateReviewDecisions(),
  String? descriptionPattern,
}) {
  final ordered = sortFilenameDatePatterns(patterns);
  final grouped = {for (final pattern in ordered) pattern.id: <FilenameDateCandidate>[]};
  final unmatched = <FilenameDateUnmatchedItem>[];
  final ambiguous = <FilenameDateAsset>[];
  final preference = decisions.dayMonthPreference;

  for (final asset in assets) {
    final dayFirst = _patternById(ordered, 'day-first');
    final monthFirst = _patternById(ordered, 'month-first');
    final dayMatch = dayFirst == null ? null : matchFilenameDate(asset.name, dayFirst);
    final monthMatch = monthFirst == null ? null : matchFilenameDate(asset.name, monthFirst);
    final datesDiffer =
        dayMatch != null &&
        monthMatch != null &&
        (dayMatch.year != monthMatch.year || dayMatch.month != monthMatch.month || dayMatch.day != monthMatch.day);

    if (datesDiffer && preference == null) {
      final moreSpecific = matchMostSpecificFilenameDate(
        asset.name,
        ordered.where((pattern) => pattern.id != 'day-first' && pattern.id != 'month-first').toList(),
      );
      if (moreSpecific == null) {
        ambiguous.add(asset);
        continue;
      }
    }

    final usablePatterns = ordered.where((pattern) {
      if (preference == 'day-first' && pattern.id == 'month-first') {
        return false;
      }
      if (preference == 'month-first' && pattern.id == 'day-first') {
        return false;
      }
      return true;
    }).toList();

    final match = matchMostSpecificFilenameDate(asset.name, usablePatterns);
    if (match == null) {
      unmatched.add(_unmatchedItem(asset, decisions, descriptionPattern));
      continue;
    }

    grouped[match.pattern.id]!.add(
      FilenameDateCandidate(
        asset: asset,
        match: match,
        proposedAt: proposeFilenameDateTime(match, filenameDateClockSource(asset)),
        keptCurrent: decisions.keptCurrentKeys.contains(asset.key),
      ),
    );
  }

  final groups = ordered
      .where((pattern) => grouped[pattern.id]!.isNotEmpty)
      .map(
        (pattern) => FilenameDatePatternGroup(
          pattern: pattern,
          candidates: grouped[pattern.id]!,
          decision: decisions.rejectedPatternIds.contains(pattern.id)
              ? FilenameDatePatternDecision.rejected
              : FilenameDatePatternDecision.pending,
        ),
      )
      .toList(growable: false);

  return FilenameDateScanResult(groups: groups, unmatched: unmatched, ambiguousDayMonth: ambiguous);
}

FilenameDateUnmatchedItem _unmatchedItem(
  FilenameDateAsset asset,
  FilenameDateReviewDecisions decisions,
  String? descriptionPattern,
) {
  final descriptionDate = descriptionPattern == null
      ? null
      : parseFilenameDateDescription(descriptionPattern, asset.description);
  return FilenameDateUnmatchedItem(
    asset: asset,
    descriptionDate: descriptionDate,
    handledLocally: !asset.isRemote && decisions.handledLocalIds.contains(asset.id),
  );
}

FilenameDatePattern? _patternById(List<FilenameDatePattern> patterns, String id) {
  for (final pattern in patterns) {
    if (pattern.id == id) {
      return pattern;
    }
  }
  return null;
}

List<FilenameDatePatternGroup> visibleFilenameDateGroups(FilenameDateScanResult result, {required bool datesToFixOnly}) {
  return result.groups.where((group) {
    if (group.decision == FilenameDatePatternDecision.rejected) {
      return !datesToFixOnly;
    }
    if (!datesToFixOnly) {
      return true;
    }
    return group.toReviewCount > 0;
  }).toList(growable: false);
}

List<FilenameDateCandidate> visibleFilenameDateCandidates(
  FilenameDatePatternGroup group, {
  required bool datesToFixOnly,
}) {
  if (!datesToFixOnly) {
    return group.candidates;
  }
  return group.pendingCandidates;
}

List<FilenameDateUnmatchedItem> visibleFilenameDateUnmatched(
  List<FilenameDateUnmatchedItem> unmatched, {
  required bool datesToFixOnly,
}) {
  if (!datesToFixOnly) {
    return unmatched;
  }
  return unmatched.where((item) => item.needsReview).toList(growable: false);
}
