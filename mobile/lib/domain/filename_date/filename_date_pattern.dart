import 'package:immich_mobile/domain/filename_date/filename_date_review.dart';

class FilenameDatePattern {
  final String id;
  final String label;
  final String regex;
  final bool builtin;

  const FilenameDatePattern({required this.id, required this.label, required this.regex, this.builtin = true});

  FilenameDatePattern copyWith({String? regex, String? label, bool? builtin}) {
    return FilenameDatePattern(
      id: id,
      label: label ?? this.label,
      regex: regex ?? this.regex,
      builtin: builtin ?? this.builtin,
    );
  }
}

class FilenameDateMatch {
  final FilenameDatePattern pattern;
  final int year;
  final int month;
  final int day;
  final int? hour;
  final int? minute;
  final int? second;

  const FilenameDateMatch({
    required this.pattern,
    required this.year,
    required this.month,
    required this.day,
    this.hour,
    this.minute,
    this.second,
  });

  bool get hasTime => hour != null && minute != null;

  DateTime get dateOnly => DateTime(year, month, day);
}

class FilenameDateAsset {
  final String id;
  final String name;
  final DateTime? createdAt;
  final DateTime? localDateTime;
  final DateTime? dateTimeOriginal;
  final String? timeZone;
  final bool isRemote;

  const FilenameDateAsset({
    required this.id,
    required this.name,
    required this.createdAt,
    required this.isRemote,
    this.localDateTime,
    this.dateTimeOriginal,
    this.timeZone,
  });
}

class FilenameDateCandidate {
  final FilenameDateAsset asset;
  final FilenameDateMatch match;
  final DateTime proposedAt;

  const FilenameDateCandidate({required this.asset, required this.match, required this.proposedAt});

  bool get alreadyMatches => filenameDateAlreadyMatches(asset, match);
}

enum FilenameDatePatternDecision { pending, accepted, rejected }

class FilenameDatePatternGroup {
  final FilenameDatePattern pattern;
  final List<FilenameDateCandidate> candidates;
  final FilenameDatePatternDecision decision;

  const FilenameDatePatternGroup({
    required this.pattern,
    required this.candidates,
    this.decision = FilenameDatePatternDecision.pending,
  });

  FilenameDatePatternGroup copyWith({
    FilenameDatePattern? pattern,
    List<FilenameDateCandidate>? candidates,
    FilenameDatePatternDecision? decision,
  }) {
    return FilenameDatePatternGroup(
      pattern: pattern ?? this.pattern,
      candidates: candidates ?? this.candidates,
      decision: decision ?? this.decision,
    );
  }

  List<FilenameDateCandidate> get pendingCandidates =>
      candidates.where((candidate) => !candidate.alreadyMatches).toList(growable: false);
}

class FilenameDateScanResult {
  final List<FilenameDatePatternGroup> groups;
  final List<FilenameDateAsset> unmatched;

  const FilenameDateScanResult({required this.groups, required this.unmatched});
}

class FilenameDateApplyItem {
  final String assetId;
  final bool isRemote;
  final String dateTime;

  const FilenameDateApplyItem({required this.assetId, required this.isRemote, required this.dateTime});
}
