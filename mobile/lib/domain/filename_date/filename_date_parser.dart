import 'package:immich_mobile/domain/filename_date/filename_date_pattern.dart';
import 'package:immich_mobile/domain/filename_date/filename_date_tokens.dart';

const builtinFilenameDatePatterns = <FilenameDatePattern>[
  FilenameDatePattern(
    id: 'camera-ymdhms',
    label: 'IMG_YYYYMMDD_HHMMSS',
    regex:
        r'(?:IMG|VID|PXL|PANO|MVIMG)[_-]?(?<year>(?:19|20)\d{2})(?<month>\d{2})(?<day>\d{2})[_-]?(?<hour>\d{2})(?<minute>\d{2})(?<second>\d{2})',
  ),
  FilenameDatePattern(
    id: 'whatsapp-ymd',
    label: 'IMG-YYYYMMDD-WA',
    regex: r'(?:IMG|VID)-(?<year>(?:19|20)\d{2})(?<month>\d{2})(?<day>\d{2})-WA\d*',
  ),
  FilenameDatePattern(
    id: 'iso-ymd',
    label: 'YYYY-MM-DD',
    regex:
        r'(?<!\d)(?<year>(?:19|20)\d{2})[-_.](?<month>\d{1,2})[-_.](?<day>\d{1,2})(?:[ T_-](?<hour>\d{2})[:.\-_]?(?<minute>\d{2})(?:[:.\-_]?(?<second>\d{2}))?)?',
  ),
  FilenameDatePattern(
    id: 'compact-ymd',
    label: 'YYYYMMDD',
    regex: r'(?<!\d)(?<year>(?:19|20)\d{2})(?<month>0[1-9]|1[0-2])(?<day>0[1-9]|[12]\d|3[01])(?!\d)',
  ),
  FilenameDatePattern(
    id: 'day-first',
    label: 'DD-MM-YYYY',
    regex: r'(?<!\d)(?<day>\d{1,2})[-_./](?<month>\d{1,2})[-_./](?<year>(?:19|20)\d{2})(?!\d)',
  ),
  FilenameDatePattern(
    id: 'month-first',
    label: 'MM-DD-YYYY',
    regex: r'(?<!\d)(?<month>\d{1,2})[-_./](?<day>\d{1,2})[-_./](?<year>(?:19|20)\d{2})(?!\d)',
  ),
];

const filenameDatePatternSpecificity = <String, int>{
  'camera-ymdhms': 0,
  'whatsapp-ymd': 1,
  'iso-ymd': 2,
  'compact-ymd': 3,
  'day-first': 4,
  'month-first': 5,
};

int filenameDatePatternRank(FilenameDatePattern pattern) {
  return filenameDatePatternSpecificity[pattern.id] ?? 6;
}

List<FilenameDatePattern> sortFilenameDatePatterns(List<FilenameDatePattern> patterns) {
  final sorted = [...patterns];
  sorted.sort((a, b) {
    final rank = filenameDatePatternRank(a).compareTo(filenameDatePatternRank(b));
    if (rank != 0) {
      return rank;
    }
    return a.label.toLowerCase().compareTo(b.label.toLowerCase());
  });
  return sorted;
}

bool isValidCalendarDate(int year, int month, int day) {
  if (year < 1800 || year > 2100 || month < 1 || month > 12 || day < 1 || day > 31) {
    return false;
  }

  final date = DateTime(year, month, day);
  return date.year == year && date.month == month && date.day == day;
}

RegExp? tryCompileFilenameDateRegex(String regex) {
  try {
    return RegExp(regex, caseSensitive: false);
  } on FormatException {
    return null;
  }
}

bool customRegexHasRequiredGroups(String regex) {
  return regex.contains('(?<year>') && regex.contains('(?<month>') && regex.contains('(?<day>');
}

bool filenameDatePatternInputIsValid(String input) {
  final compiled = compileFilenameDatePatternInput(input);
  if (compiled == null) {
    return false;
  }
  return filenameDatePatternLooksLikeRegex(compiled) &&
      customRegexHasRequiredGroups(compiled) &&
      tryCompileFilenameDateRegex(compiled) != null;
}

FilenameDateMatch? matchFilenameDate(String filename, FilenameDatePattern pattern) {
  final compiled = tryCompileFilenameDateRegex(pattern.regex);
  if (compiled == null) {
    return null;
  }

  final match = compiled.firstMatch(filename);
  if (match == null) {
    return null;
  }

  final yearRaw = _namedGroup(match, 'year') ?? '';
  var year = int.tryParse(yearRaw);
  final month = int.tryParse(_namedGroup(match, 'month') ?? '');
  final day = int.tryParse(_namedGroup(match, 'day') ?? '');
  if (year != null && yearRaw.length == 2) {
    year += year >= 70 ? 1900 : 2000;
  }
  if (year == null || month == null || day == null || !isValidCalendarDate(year, month, day)) {
    return null;
  }

  final hour = int.tryParse(_namedGroup(match, 'hour') ?? '');
  final minute = int.tryParse(_namedGroup(match, 'minute') ?? '');
  final second = int.tryParse(_namedGroup(match, 'second') ?? '') ?? 0;
  final hasValidTime = hour != null && minute != null && hour >= 0 && hour <= 23 && minute >= 0 && minute <= 59;

  return FilenameDateMatch(
    pattern: pattern,
    year: year,
    month: month,
    day: day,
    hour: hasValidTime ? hour : null,
    minute: hasValidTime ? minute : null,
    second: hasValidTime ? (second < 0 ? 0 : (second > 59 ? 59 : second)) : null,
  );
}

({int start, int end})? filenameDateMatchSpan(String filename, FilenameDatePattern pattern) {
  final compiled = tryCompileFilenameDateRegex(pattern.regex);
  final match = compiled?.firstMatch(filename);
  if (match == null) {
    return null;
  }
  return (start: match.start, end: match.end);
}

List<FilenameDateMatch> matchAllFilenameDates(String filename, List<FilenameDatePattern> patterns) {
  final matches = <FilenameDateMatch>[];
  for (final pattern in patterns) {
    final match = matchFilenameDate(filename, pattern);
    if (match != null) {
      matches.add(match);
    }
  }
  return matches;
}

FilenameDateMatch? matchMostSpecificFilenameDate(String filename, List<FilenameDatePattern> patterns) {
  for (final pattern in sortFilenameDatePatterns(patterns)) {
    final match = matchFilenameDate(filename, pattern);
    if (match != null) {
      return match;
    }
  }
  return null;
}

String? _namedGroup(Match match, String name) {
  if (match is! RegExpMatch) {
    return null;
  }

  try {
    return match.namedGroup(name);
  } on ArgumentError {
    return null;
  }
}

DateTime proposeFilenameDateTime(FilenameDateMatch match, DateTime? current) {
  if (match.hasTime) {
    return DateTime(match.year, match.month, match.day, match.hour!, match.minute!, match.second ?? 0);
  }

  if (current == null) {
    return DateTime(match.year, match.month, match.day);
  }

  final localCurrent = current.toLocal();
  return DateTime(match.year, match.month, match.day, localCurrent.hour, localCurrent.minute, localCurrent.second);
}

String buildFilenameDateRegexFromMarks({
  required String filename,
  required int yearStart,
  required int yearEnd,
  required int monthStart,
  required int monthEnd,
  required int dayStart,
  required int dayEnd,
  int? hourStart,
  int? hourEnd,
  int? minuteStart,
  int? minuteEnd,
  int? secondStart,
  int? secondEnd,
}) {
  final marks = <({int start, int end, String group, String pattern})>[
    (start: yearStart, end: yearEnd, group: 'year', pattern: yearEnd - yearStart == 2 ? r'\d{2}' : r'\d{4}'),
    (start: monthStart, end: monthEnd, group: 'month', pattern: r'\d{1,2}'),
    (start: dayStart, end: dayEnd, group: 'day', pattern: r'\d{1,2}'),
  ];
  if (hourStart != null && hourEnd != null) {
    marks.add((start: hourStart, end: hourEnd, group: 'hour', pattern: r'\d{2}'));
  }
  if (minuteStart != null && minuteEnd != null) {
    marks.add((start: minuteStart, end: minuteEnd, group: 'minute', pattern: r'\d{2}'));
  }
  if (secondStart != null && secondEnd != null) {
    marks.add((start: secondStart, end: secondEnd, group: 'second', pattern: r'\d{2}'));
  }
  marks.sort((a, b) => a.start.compareTo(b.start));

  final buffer = StringBuffer();
  var cursor = 0;
  for (final mark in marks) {
    if (mark.start < cursor || mark.end > filename.length || mark.start >= mark.end) {
      throw ArgumentError('Date marks must be non-overlapping ranges inside the filename');
    }
    buffer.write(RegExp.escape(filename.substring(cursor, mark.start)));
    buffer.write('(?<${mark.group}>${mark.pattern})');
    cursor = mark.end;
  }
  buffer.write(RegExp.escape(filename.substring(cursor)));
  return buffer.toString();
}
