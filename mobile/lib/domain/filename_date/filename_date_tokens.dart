/// Regex pieces inserted by the pattern editor buttons.
class FilenameDateRegexInsert {
  const FilenameDateRegexInsert({required this.label, required this.text, this.cursorBack = 0});

  final String label;
  final String text;
  final int cursorBack;
}

const filenameDateRegexInserts = <FilenameDateRegexInsert>[
  FilenameDateRegexInsert(label: r'\d', text: r'\d'),
  FilenameDateRegexInsert(label: '{2}', text: '{2}'),
  FilenameDateRegexInsert(label: '(?<year>)', text: '(?<year>)', cursorBack: 1),
  FilenameDateRegexInsert(label: '(?<month>)', text: '(?<month>)', cursorBack: 1),
  FilenameDateRegexInsert(label: '(?<day>)', text: '(?<day>)', cursorBack: 1),
  FilenameDateRegexInsert(label: '(?<hour>)', text: '(?<hour>)', cursorBack: 1),
  FilenameDateRegexInsert(label: '(?<minute>)', text: '(?<minute>)', cursorBack: 1),
  FilenameDateRegexInsert(label: '(?<second>)', text: '(?<second>)', cursorBack: 1),
  FilenameDateRegexInsert(label: r'(?<!\d)', text: r'(?<!\d)'),
  FilenameDateRegexInsert(label: r'(?!\d)', text: r'(?!\d)'),
];

/// Legacy token names kept only to migrate patterns saved before raw regex input.
const filenameDateInsertTokens = <String>['YY', 'YYYY', 'DD', 'MM', 'HH', 'MM'];

bool filenameDatePatternLooksLikeRegex(String value) {
  return value.contains('(?<') || value.contains(r'\d') || value.contains('(?:');
}

bool filenameDateTokensHaveRequiredParts(String pattern) {
  final hasYear = pattern.contains('YYYY') || pattern.contains('YY');
  return hasYear && pattern.contains('MM') && pattern.contains('DD');
}

({String text, int cursor}) insertFilenameDateTokenAt({
  required String text,
  required int start,
  required int end,
  required String token,
  int cursorBack = 0,
}) {
  var from = start;
  var to = end;
  if (from < 0 || to < 0) {
    from = text.length;
    to = text.length;
  }
  if (from > to) {
    final swap = from;
    from = to;
    to = swap;
  }
  from = from.clamp(0, text.length);
  to = to.clamp(0, text.length);
  final next = text.replaceRange(from, to, token);
  final cursor = (from + token.length - cursorBack).clamp(0, next.length);
  return (text: next, cursor: cursor);
}

String? compileFilenameDatePatternInput(String input) {
  final trimmed = input.trim();
  if (trimmed.isEmpty) {
    return null;
  }
  if (!filenameDatePatternLooksLikeRegex(trimmed)) {
    return null;
  }
  return trimmed;
}

String filenameDatePatternEditorText({required String label, required String regex}) {
  final migrated = migrateFilenameDateStoredPattern(label: label, regex: regex);
  if (migrated.regex.trim().isNotEmpty) {
    return migrated.regex;
  }
  return migrated.label;
}

({String label, String regex}) migrateFilenameDateStoredPattern({required String label, required String regex}) {
  final trimmedRegex = regex.trim();
  final trimmedLabel = label.trim();
  if (_storedRegexHasRequiredGroups(trimmedRegex)) {
    final labelLooksLikeTokens =
        trimmedLabel.isNotEmpty &&
        !filenameDatePatternLooksLikeRegex(trimmedLabel) &&
        filenameDateTokensHaveRequiredParts(trimmedLabel);
    return (
      label: labelLooksLikeTokens ? trimmedRegex : (trimmedLabel.isEmpty ? trimmedRegex : trimmedLabel),
      regex: trimmedRegex,
    );
  }

  final converted = filenameDateTokensToRegex(trimmedLabel) ?? filenameDateTokensToRegex(trimmedRegex);
  if (converted != null) {
    return (label: converted, regex: converted);
  }
  return (label: trimmedLabel.isEmpty ? trimmedRegex : trimmedLabel, regex: trimmedRegex);
}

bool _storedRegexHasRequiredGroups(String regex) {
  return regex.contains('(?<year>') && regex.contains('(?<month>') && regex.contains('(?<day>');
}

String? filenameDateTokensToRegex(String pattern) {
  if (!filenameDateTokensHaveRequiredParts(pattern)) {
    return null;
  }

  final buffer = StringBuffer();
  var i = 0;
  var seenMonth = false;
  var seenYear = false;
  var seenDay = false;

  while (i < pattern.length) {
    if (pattern.startsWith('YYYY', i)) {
      buffer.write(r'(?<year>(?:19|20)\d{2})');
      seenYear = true;
      i += 4;
      continue;
    }
    if (pattern.startsWith('YY', i)) {
      buffer.write(r'(?<year>\d{2})');
      seenYear = true;
      i += 2;
      continue;
    }
    if (pattern.startsWith('DD', i)) {
      buffer.write(_digitGroup('day', pattern, i, 2));
      seenDay = true;
      i += 2;
      continue;
    }
    if (pattern.startsWith('HH', i)) {
      buffer.write(r'(?<hour>\d{2})');
      i += 2;
      continue;
    }
    if (pattern.startsWith('SS', i)) {
      buffer.write(r'(?<second>\d{2})');
      i += 2;
      continue;
    }
    if (pattern.startsWith('MM', i)) {
      if (!seenMonth) {
        buffer.write(_digitGroup('month', pattern, i, 2));
        seenMonth = true;
      } else {
        buffer.write(r'(?<minute>\d{2})');
      }
      i += 2;
      continue;
    }

    buffer.write(RegExp.escape(pattern[i]));
    i += 1;
  }

  if (!seenYear || !seenMonth || !seenDay) {
    return null;
  }
  return buffer.toString();
}

String? filenameDateRegexToTokens(String regex) {
  var text = regex;
  text = text.replaceAll(RegExp(r'\(\?<year>\(\?:19\|20\)\\d\{2\}\)'), 'YYYY');
  text = text.replaceAll(RegExp(r'\(\?<year>\\d\{4\}\)'), 'YYYY');
  text = text.replaceAll(RegExp(r'\(\?<year>\\d\{2\}\)'), 'YY');
  text = text.replaceAll(RegExp(r'\(\?<month>[^)]+\)'), 'MM');
  text = text.replaceAll(RegExp(r'\(\?<day>[^)]+\)'), 'DD');
  text = text.replaceAll(RegExp(r'\(\?<hour>[^)]+\)'), 'HH');
  text = text.replaceAll(RegExp(r'\(\?<minute>[^)]+\)'), 'MM');
  text = text.replaceAll(RegExp(r'\(\?<second>[^)]+\)'), 'SS');
  text = text.replaceAll(RegExp(r'\(\?<![^)]*\)'), '');
  text = text.replaceAll(RegExp(r'\(\?![^)]*\)'), '');
  text = text.replaceAll(RegExp(r'\(\?:[^)]*\)'), '');
  text = text.replaceAllMapped(RegExp(r'\\(.)'), (match) => match.group(1)!);

  if (text.contains('(?') || text.contains(r'\') || text.contains('|')) {
    return null;
  }
  if (!filenameDateTokensHaveRequiredParts(text)) {
    return null;
  }
  return text;
}

String _digitGroup(String name, String pattern, int index, int tokenLength) {
  final before = index > 0 ? pattern[index - 1] : '';
  final afterIndex = index + tokenLength;
  final after = afterIndex < pattern.length ? pattern[afterIndex] : '';
  final flexible = !_isTokenNeighbor(before) && !_isTokenNeighbor(after);
  return flexible ? '(?<$name>\\d{1,2})' : '(?<$name>\\d{2})';
}

bool _isTokenNeighbor(String value) {
  if (value.isEmpty) {
    return false;
  }
  return RegExp(r'[A-Za-z0-9]').hasMatch(value);
}
