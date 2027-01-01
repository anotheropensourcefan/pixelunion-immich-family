import 'package:immich_mobile/domain/filename_date/filename_date_review.dart';
import 'package:immich_mobile/domain/models/asset/base_asset.model.dart';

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
  final String? description;
  final bool isRemote;
  final bool isFavorite;
  final AssetType type;
  final AssetVisibility visibility;
  final List<String> albumIds;

  const FilenameDateAsset({
    required this.id,
    required this.name,
    required this.createdAt,
    required this.isRemote,
    this.localDateTime,
    this.dateTimeOriginal,
    this.timeZone,
    this.description,
    this.isFavorite = false,
    this.type = AssetType.other,
    this.visibility = AssetVisibility.timeline,
    this.albumIds = const [],
  });

  String get key => isRemote ? 'remote:$id' : 'local:$id';
}

class FilenameDateCandidate {
  final FilenameDateAsset asset;
  final FilenameDateMatch match;
  final DateTime proposedAt;
  final bool keptCurrent;

  const FilenameDateCandidate({
    required this.asset,
    required this.match,
    required this.proposedAt,
    this.keptCurrent = false,
  });

  bool get alreadyMatches => filenameDateAlreadyMatches(asset, match);

  bool get needsReview => !alreadyMatches && !keptCurrent;

  FilenameDateCandidate copyWith({DateTime? proposedAt, bool? keptCurrent}) {
    return FilenameDateCandidate(
      asset: asset,
      match: match,
      proposedAt: proposedAt ?? this.proposedAt,
      keptCurrent: keptCurrent ?? this.keptCurrent,
    );
  }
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
      candidates.where((candidate) => candidate.needsReview).toList(growable: false);

  int get matchingCount => candidates.length;

  int get alreadyCorrectCount => candidates.where((candidate) => !candidate.needsReview).length;

  int get toReviewCount => pendingCandidates.length;
}

class FilenameDateUnmatchedItem {
  final FilenameDateAsset asset;
  final DateTime? descriptionDate;
  final bool handledLocally;
  final DateTime? chosenAt;

  const FilenameDateUnmatchedItem({
    required this.asset,
    this.descriptionDate,
    this.handledLocally = false,
    this.chosenAt,
  });

  bool get alreadyCorrect {
    if (handledLocally) {
      return true;
    }

    final descriptionDate = this.descriptionDate;
    if (descriptionDate == null) {
      return false;
    }

    final existing = existingFilenameCalendarDate(asset);
    if (existing == null) {
      return false;
    }

    return existing.year == descriptionDate.year &&
        existing.month == descriptionDate.month &&
        existing.day == descriptionDate.day;
  }

  bool get needsReview => !alreadyCorrect;

  FilenameDateUnmatchedItem copyWith({DateTime? chosenAt, bool? handledLocally}) {
    return FilenameDateUnmatchedItem(
      asset: asset,
      descriptionDate: descriptionDate,
      handledLocally: handledLocally ?? this.handledLocally,
      chosenAt: chosenAt ?? this.chosenAt,
    );
  }
}

class FilenameDateScanResult {
  final List<FilenameDatePatternGroup> groups;
  final List<FilenameDateUnmatchedItem> unmatched;
  final List<FilenameDateAsset> ambiguousDayMonth;

  const FilenameDateScanResult({required this.groups, required this.unmatched, this.ambiguousDayMonth = const []});

  FilenameDateScanResult copyWith({
    List<FilenameDatePatternGroup>? groups,
    List<FilenameDateUnmatchedItem>? unmatched,
    List<FilenameDateAsset>? ambiguousDayMonth,
  }) {
    return FilenameDateScanResult(
      groups: groups ?? this.groups,
      unmatched: unmatched ?? this.unmatched,
      ambiguousDayMonth: ambiguousDayMonth ?? this.ambiguousDayMonth,
    );
  }
}

class FilenameDateApplyItem {
  final String assetId;
  final bool isRemote;
  final String dateTime;

  const FilenameDateApplyItem({required this.assetId, required this.isRemote, required this.dateTime});
}

class FilenameDateReviewDecisions {
  final Set<String> keptCurrentKeys;
  final Set<String> rejectedPatternIds;
  final Set<String> handledLocalIds;
  final String? dayMonthPreference;

  const FilenameDateReviewDecisions({
    this.keptCurrentKeys = const {},
    this.rejectedPatternIds = const {},
    this.handledLocalIds = const {},
    this.dayMonthPreference,
  });

  FilenameDateReviewDecisions copyWith({
    Set<String>? keptCurrentKeys,
    Set<String>? rejectedPatternIds,
    Set<String>? handledLocalIds,
    String? dayMonthPreference,
    bool clearDayMonthPreference = false,
  }) {
    return FilenameDateReviewDecisions(
      keptCurrentKeys: keptCurrentKeys ?? this.keptCurrentKeys,
      rejectedPatternIds: rejectedPatternIds ?? this.rejectedPatternIds,
      handledLocalIds: handledLocalIds ?? this.handledLocalIds,
      dayMonthPreference: clearDayMonthPreference ? null : (dayMonthPreference ?? this.dayMonthPreference),
    );
  }

  Map<String, Object?> toJson() => {
    'keptCurrentKeys': keptCurrentKeys.toList(),
    'rejectedPatternIds': rejectedPatternIds.toList(),
    'handledLocalIds': handledLocalIds.toList(),
    'dayMonthPreference': dayMonthPreference,
  };

  factory FilenameDateReviewDecisions.fromJson(Map<String, dynamic> json) {
    Set<String> readSet(String key) {
      final value = json[key];
      if (value is! List) {
        return {};
      }
      return value.map((item) => item.toString()).toSet();
    }

    return FilenameDateReviewDecisions(
      keptCurrentKeys: readSet('keptCurrentKeys'),
      rejectedPatternIds: readSet('rejectedPatternIds'),
      handledLocalIds: readSet('handledLocalIds'),
      dayMonthPreference: json['dayMonthPreference']?.toString(),
    );
  }
}
