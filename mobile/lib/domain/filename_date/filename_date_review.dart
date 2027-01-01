import 'package:immich_mobile/domain/filename_date/filename_date_pattern.dart';
import 'package:timezone/timezone.dart';

/// Calendar date used to decide whether a photo already has the filename date.
///
/// Prefers remote `localDateTime` (already stored in the photo's local wall
/// time), then EXIF `dateTimeOriginal` with its timezone, then local
/// `createdAt`. Returns null when no existing date is available so the photo
/// is not skipped.
DateTime? existingFilenameCalendarDate(FilenameDateAsset asset) {
  final localDateTime = asset.localDateTime;
  if (localDateTime != null) {
    return DateTime(localDateTime.year, localDateTime.month, localDateTime.day);
  }

  final dateTimeOriginal = asset.dateTimeOriginal;
  if (dateTimeOriginal != null) {
    final resolved = resolveFilenameDateOriginal(dateTimeOriginal, asset.timeZone);
    return DateTime(resolved.year, resolved.month, resolved.day);
  }

  final createdAt = asset.createdAt;
  if (createdAt != null) {
    final local = createdAt.toLocal();
    return DateTime(local.year, local.month, local.day);
  }

  return null;
}

DateTime resolveFilenameDateOriginal(DateTime dateTimeOriginal, String? timeZone) {
  if (timeZone == null || timeZone.isEmpty) {
    return dateTimeOriginal.toLocal();
  }

  final utc = dateTimeOriginal.toUtc();
  try {
    final local = TZDateTime.from(utc, getLocation(timeZone));
    return DateTime(local.year, local.month, local.day, local.hour, local.minute, local.second);
  } on LocationNotFoundException {
    final match = RegExp(r'^utc(?:([+-]\d{1,2})(?::(\d{2}))?)?$', caseSensitive: false).firstMatch(timeZone);
    if (match != null) {
      final hours = int.parse(match.group(1) ?? '0');
      final minutes = int.parse(match.group(2) ?? '0');
      final shifted = utc.add(Duration(hours: hours, minutes: hours.isNegative ? -minutes : minutes));
      return DateTime(shifted.year, shifted.month, shifted.day, shifted.hour, shifted.minute, shifted.second);
    }
  }

  return utc;
}

/// Clock used when the filename has a date but no time.
DateTime? filenameDateClockSource(FilenameDateAsset asset) {
  final localDateTime = asset.localDateTime;
  if (localDateTime != null) {
    return DateTime(
      localDateTime.year,
      localDateTime.month,
      localDateTime.day,
      localDateTime.hour,
      localDateTime.minute,
      localDateTime.second,
    );
  }

  final dateTimeOriginal = asset.dateTimeOriginal;
  if (dateTimeOriginal != null) {
    return _wallClock(resolveFilenameDateOriginal(dateTimeOriginal, asset.timeZone));
  }

  final createdAt = asset.createdAt;
  if (createdAt == null) {
    return null;
  }

  return _wallClock(createdAt.toLocal());
}

DateTime _wallClock(DateTime value) {
  return DateTime(value.year, value.month, value.day, value.hour, value.minute, value.second);
}

bool filenameDateAlreadyMatches(FilenameDateAsset asset, FilenameDateMatch match) {
  final existing = existingFilenameCalendarDate(asset);
  if (existing == null) {
    return false;
  }

  return existing.year == match.year && existing.month == match.month && existing.day == match.day;
}

String formatFilenameDateProposal(DateTime proposedAt) {
  String two(int value) => value.toString().padLeft(2, '0');
  return '${proposedAt.year.toString().padLeft(4, '0')}-${two(proposedAt.month)}-${two(proposedAt.day)} ${two(proposedAt.hour)}:${two(proposedAt.minute)}:${two(proposedAt.second)}';
}

DateTime? filenameDateDisplayDateTime(FilenameDateAsset asset) {
  return filenameDateClockSource(asset);
}

bool filenameDateCurrentDiffers(FilenameDateCandidate candidate) {
  return candidate.needsReview;
}

List<FilenameDateMatchLine> filenameDatePendingMatchLines(FilenameDatePatternGroup group) {
  return filenameDateMatchLines(group).where((line) => !line.skipped).toList(growable: false);
}

/// Every match in the pattern, including photos whose calendar date already matches.
/// Call this only after a pattern is opened; the overview uses counts instead.
List<FilenameDateMatchLine> filenameDateMatchLines(FilenameDatePatternGroup group) {
  return [
    for (final candidate in group.candidates)
      FilenameDateMatchLine(
        filename: candidate.asset.name,
        proposedAt: candidate.proposedAt,
        proposedDate: formatFilenameDateProposal(candidate.proposedAt),
        currentAt: filenameDateDisplayDateTime(candidate.asset),
        skipped: !candidate.needsReview,
        keptCurrent: candidate.keptCurrent,
      ),
  ];
}

class FilenameDateMatchLine {
  final String filename;
  final DateTime proposedAt;
  final String proposedDate;
  final DateTime? currentAt;
  final bool skipped;
  final bool keptCurrent;

  const FilenameDateMatchLine({
    required this.filename,
    required this.proposedAt,
    required this.proposedDate,
    this.currentAt,
    this.skipped = false,
    this.keptCurrent = false,
  });

  String get summary => '$filename -> $proposedDate';
}
