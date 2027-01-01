const defaultFilenameDateDescriptionPattern = 'YYMMDD {filename}';

String formatFilenameDateDescription(String pattern, DateTime date, String filename) {
  String two(int value) => value.toString().padLeft(2, '0');
  return pattern
      .replaceAll('YYYY', date.year.toString().padLeft(4, '0'))
      .replaceAll('YY', two(date.year % 100))
      .replaceAll('MM', two(date.month))
      .replaceAll('DD', two(date.day))
      .replaceAll('{filename}', filename);
}

String prependFilenameDateDescription(String line, String? existing) {
  final trimmedExisting = existing?.trim() ?? '';
  if (trimmedExisting.isEmpty) {
    return line;
  }
  if (trimmedExisting == line || trimmedExisting.startsWith('$line\n')) {
    return trimmedExisting;
  }
  return '$line\n$trimmedExisting';
}

DateTime? parseFilenameDateDescription(String pattern, String? description) {
  if (description == null || description.trim().isEmpty) {
    return null;
  }

  final firstLine = description.trim().split('\n').first.trim();
  final regex = _descriptionPatternToRegex(pattern);
  if (regex == null) {
    return null;
  }

  final match = regex.firstMatch(firstLine);
  if (match == null) {
    return null;
  }

  final yearRaw = match.namedGroup('year');
  final monthRaw = match.namedGroup('month');
  final dayRaw = match.namedGroup('day');
  if (yearRaw == null || monthRaw == null || dayRaw == null) {
    return null;
  }

  var year = int.tryParse(yearRaw);
  final month = int.tryParse(monthRaw);
  final day = int.tryParse(dayRaw);
  if (year == null || month == null || day == null) {
    return null;
  }
  if (yearRaw.length == 2) {
    year += year >= 70 ? 1900 : 2000;
  }

  final date = DateTime(year, month, day);
  if (date.year != year || date.month != month || date.day != day) {
    return null;
  }
  return date;
}

RegExp? _descriptionPatternToRegex(String pattern) {
  final buffer = StringBuffer('^');
  var i = 0;
  while (i < pattern.length) {
    if (pattern.startsWith('YYYY', i)) {
      buffer.write(r'(?<year>\d{4})');
      i += 4;
      continue;
    }
    if (pattern.startsWith('YY', i)) {
      buffer.write(r'(?<year>\d{2})');
      i += 2;
      continue;
    }
    if (pattern.startsWith('MM', i)) {
      buffer.write(r'(?<month>\d{2})');
      i += 2;
      continue;
    }
    if (pattern.startsWith('DD', i)) {
      buffer.write(r'(?<day>\d{2})');
      i += 2;
      continue;
    }
    if (pattern.startsWith('{filename}', i)) {
      buffer.write(r'.+');
      i += '{filename}'.length;
      continue;
    }
    buffer.write(RegExp.escape(pattern[i]));
    i += 1;
  }
  buffer.write(r'$');

  try {
    return RegExp(buffer.toString(), caseSensitive: false);
  } on FormatException {
    return null;
  }
}
