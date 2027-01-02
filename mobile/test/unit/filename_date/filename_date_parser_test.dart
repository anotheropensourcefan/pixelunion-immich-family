import 'package:flutter_test/flutter_test.dart';
import 'package:immich_mobile/domain/filename_date/filename_date_apply.dart';
import 'package:immich_mobile/domain/filename_date/filename_date_description.dart';
import 'package:immich_mobile/domain/filename_date/filename_date_parser.dart';
import 'package:immich_mobile/domain/filename_date/filename_date_pattern.dart';
import 'package:immich_mobile/domain/filename_date/filename_date_review.dart';
import 'package:immich_mobile/domain/filename_date/filename_date_scanner.dart';
import 'package:immich_mobile/domain/filename_date/filename_date_tokens.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:timezone/data/latest.dart';

void main() {
  setUpAll(() async {
    initializeTimeZones();
    await initializeDateFormatting('en');
  });

  const compact = FilenameDatePattern(
    id: 'compact-ymd',
    label: 'YYYYMMDD',
    regex: r'(?<!\d)(?<year>(?:19|20)\d{2})(?<month>0[1-9]|1[0-2])(?<day>0[1-9]|[12]\d|3[01])(?!\d)',
  );

  test('parses 20261218 photo de mamie as 18 December 2026', () {
    final match = matchFilenameDate('20261218 photo de mamie.jpg', compact);
    expect(match, isNotNull);
    expect(match!.year, 2026);
    expect(match.month, 12);
    expect(match.day, 18);
    expect(match.hasTime, isFalse);
  });

  test('detects mixed patterns in one library', () {
    final assets = [
      FilenameDateAsset(
        id: '1',
        name: '20261218 photo de mamie.jpg',
        createdAt: DateTime(2020, 1, 1, 8),
        isRemote: true,
      ),
      FilenameDateAsset(id: '2', name: 'IMG_20240102_153045.jpg', createdAt: DateTime(2020, 1, 1, 8), isRemote: true),
      FilenameDateAsset(id: '3', name: 'holiday.jpg', createdAt: DateTime(2020, 1, 1, 8), isRemote: true),
    ];

    final result = scanFilenameDates(assets, builtinFilenameDatePatterns);
    expect(result.groups.map((group) => group.pattern.id), containsAll(['compact-ymd', 'camera-ymdhms']));
    expect(result.unmatched.map((item) => item.asset.name), ['holiday.jpg']);
  });

  test('rejects impossible dates', () {
    expect(matchFilenameDate('20261340 photo.jpg', compact), isNull);
    expect(isValidCalendarDate(2026, 2, 30), isFalse);
  });

  test('matches a custom regex with named groups', () {
    const custom = FilenameDatePattern(
      id: 'custom',
      label: 'custom',
      regex: r'mamie-(?<day>\d{2})(?<month>\d{2})(?<year>\d{4})',
      builtin: false,
    );
    final match = matchFilenameDate('mamie-18122026.jpg', custom);
    expect(match?.year, 2026);
    expect(match?.month, 12);
    expect(match?.day, 18);
  });

  test('skips assets whose current calendar date already matches', () {
    final assets = [
      FilenameDateAsset(
        id: '1',
        name: '20261218 photo de mamie.jpg',
        createdAt: DateTime(2026, 12, 18, 9, 30),
        isRemote: true,
      ),
    ];
    final result = scanFilenameDates(assets, builtinFilenameDatePatterns);
    expect(result.groups.single.pendingCandidates, isEmpty);
    expect(filenameDatePendingMatchLines(result.groups.single), isEmpty);
  });

  test('does not skip when the existing date is missing', () {
    final assets = [
      const FilenameDateAsset(id: '1', name: '20261218 photo de mamie.jpg', createdAt: null, isRemote: true),
    ];
    final result = scanFilenameDates(assets, builtinFilenameDatePatterns);
    expect(result.groups.single.pendingCandidates, hasLength(1));
  });

  test('uses localDateTime calendar date when deciding to skip', () {
    final alreadyCorrect = scanFilenameDates([
      FilenameDateAsset(
        id: '1',
        name: '20261218 photo de mamie.jpg',
        createdAt: DateTime(2020, 1, 1, 8),
        localDateTime: DateTime(2026, 12, 18, 10),
        isRemote: true,
      ),
    ], builtinFilenameDatePatterns);
    expect(alreadyCorrect.groups.single.pendingCandidates, isEmpty);

    final needsChange = scanFilenameDates([
      FilenameDateAsset(
        id: '2',
        name: '20261218 photo de mamie.jpg',
        createdAt: DateTime(2026, 12, 18, 9, 30),
        localDateTime: DateTime(2020, 1, 1, 8),
        isRemote: true,
      ),
    ], builtinFilenameDatePatterns);
    expect(needsChange.groups.single.pendingCandidates, hasLength(1));
  });

  test('compares dateTimeOriginal using its timezone offset', () {
    final result = scanFilenameDates([
      FilenameDateAsset(
        id: '1',
        name: '20261218 photo de mamie.jpg',
        createdAt: DateTime.utc(2020, 1, 1),
        dateTimeOriginal: DateTime.utc(2026, 12, 17, 23, 30),
        timeZone: 'UTC+01:00',
        isRemote: true,
      ),
    ], builtinFilenameDatePatterns);
    expect(result.groups.single.pendingCandidates, isEmpty);
  });

  test('lists every pending filename to proposed date without truncation', () {
    final assets = [
      for (var i = 0; i < 35; i++)
        FilenameDateAsset(id: '$i', name: '20261218 photo $i.jpg', createdAt: DateTime(2020, 1, 1, 8), isRemote: true),
    ];
    final result = scanFilenameDates(assets, [compact]);
    final lines = filenameDatePendingMatchLines(result.groups.single);
    expect(lines, hasLength(35));
    expect(lines.map((line) => line.filename), assets.map((asset) => asset.name));
    expect(lines.every((line) => line.proposedDate.startsWith('2026-12-18')), isTrue);
    expect(lines.first.summary, '${assets.first.name} -> ${lines.first.proposedDate}');
  });

  test('lists every filename to proposed date inside a pattern without truncation', () {
    final assets = [
      FilenameDateAsset(
        id: 'keep',
        name: '20261218 already.jpg',
        createdAt: DateTime(2026, 12, 18, 9, 30),
        isRemote: true,
      ),
      for (var i = 0; i < 35; i++)
        FilenameDateAsset(id: '$i', name: '20261218 photo $i.jpg', createdAt: DateTime(2020, 1, 1, 8), isRemote: true),
    ];
    final result = scanFilenameDates(assets, [compact]);
    final group = result.groups.single;
    final lines = filenameDateMatchLines(group);
    expect(group.pendingCandidates, hasLength(35));
    expect(lines, hasLength(36));
    expect(lines.map((line) => line.filename), assets.map((asset) => asset.name));
    expect(lines.first.skipped, isTrue);
    expect(lines.skip(1).every((line) => !line.skipped), isTrue);
    expect(lines.every((line) => line.proposedDate.startsWith('2026-12-18')), isTrue);
  });

  test('pattern overview counts stay available without building match lines', () {
    final assets = [
      FilenameDateAsset(
        id: 'keep',
        name: '20261218 already.jpg',
        createdAt: DateTime(2026, 12, 18, 9, 30),
        isRemote: true,
      ),
      FilenameDateAsset(id: 'fix', name: '20261218 change.jpg', createdAt: DateTime(2020, 1, 1, 8), isRemote: true),
    ];
    final group = scanFilenameDates(assets, [compact]).groups.single;
    expect(group.candidates, hasLength(2));
    expect(group.pendingCandidates, hasLength(1));
  });

  test('accepted updates skip photos whose date already matches', () {
    final assets = [
      FilenameDateAsset(
        id: 'keep',
        name: '20261218 already.jpg',
        createdAt: DateTime(2026, 12, 18, 9, 30),
        isRemote: true,
      ),
      FilenameDateAsset(id: 'fix', name: '20261218 change.jpg', createdAt: DateTime(2020, 1, 1, 8), isRemote: true),
    ];
    final result = scanFilenameDates(assets, [compact]);
    final accepted = result.groups.single.copyWith(decision: FilenameDatePatternDecision.accepted);
    final updates = collectAcceptedFilenameDateUpdates([accepted]);
    expect(updates.map((item) => item.assetId), ['fix']);
  });

  test('uses filename time when present and keeps current time of day otherwise', () {
    final camera = builtinFilenameDatePatterns.firstWhere((pattern) => pattern.id == 'camera-ymdhms');
    final timed = matchFilenameDate('IMG_20261218_091530.jpg', camera);
    expect(timed?.hasTime, isTrue);
    expect(proposeFilenameDateTime(timed!, DateTime(2020, 1, 1, 8, 15, 22)), DateTime(2026, 12, 18, 9, 15, 30));

    final compactMatch = matchFilenameDate('20261218 photo de mamie.jpg', compact);
    expect(proposeFilenameDateTime(compactMatch!, DateTime(2020, 1, 1, 8, 15, 22)), DateTime(2026, 12, 18, 8, 15, 22));
  });

  test('matches ISO, WhatsApp, and day-first names as separate patterns', () {
    final iso = builtinFilenameDatePatterns.firstWhere((pattern) => pattern.id == 'iso-ymd');
    final whatsapp = builtinFilenameDatePatterns.firstWhere((pattern) => pattern.id == 'whatsapp-ymd');
    final dayFirstPattern = builtinFilenameDatePatterns.firstWhere((pattern) => pattern.id == 'day-first');
    final monthFirstPattern = builtinFilenameDatePatterns.firstWhere((pattern) => pattern.id == 'month-first');

    expect(matchFilenameDate('2026-12-18 photo.jpg', iso)?.day, 18);
    expect(matchFilenameDate('2026_12_18 photo.jpg', iso)?.month, 12);
    expect(matchFilenameDate('IMG-20261218-WA0001.jpg', whatsapp)?.year, 2026);

    final dayFirst = matchFilenameDate('05-06-2026 mamie.jpg', dayFirstPattern);
    final monthFirst = matchFilenameDate('05-06-2026 mamie.jpg', monthFirstPattern);
    expect(dayFirst?.day, 5);
    expect(dayFirst?.month, 6);
    expect(monthFirst?.month, 5);
    expect(monthFirst?.day, 6);
  });

  test('groups remote updates by exact datetime string', () {
    final items = [
      const FilenameDateApplyItem(assetId: 'a', isRemote: true, dateTime: '2026-12-18T09:30:00+01:00'),
      const FilenameDateApplyItem(assetId: 'b', isRemote: true, dateTime: '2026-12-18T09:30:00+01:00'),
      const FilenameDateApplyItem(assetId: 'c', isRemote: true, dateTime: '2026-12-19T10:00:00+01:00'),
      const FilenameDateApplyItem(assetId: 'd', isRemote: false, dateTime: '2026-12-18T09:30:00+01:00'),
    ];

    final grouped = groupRemoteFilenameDateUpdates(items);
    expect(grouped['2026-12-18T09:30:00+01:00'], ['a', 'b']);
    expect(grouped['2026-12-19T10:00:00+01:00'], ['c']);
    expect(grouped.length, 2);
  });

  test('treats same calendar day as already correct even when the clock time differs', () {
    final result = scanFilenameDates([
      FilenameDateAsset(
        id: '1',
        name: '20261218 photo de mamie.jpg',
        createdAt: DateTime(2026, 12, 18, 21, 45),
        isRemote: true,
      ),
    ], [compact]);
    expect(result.groups.single.pendingCandidates, isEmpty);
    expect(filenameDateCurrentDiffers(result.groups.single.candidates.single), isFalse);
  });

  test('assigns a camera filename to the most specific pattern only', () {
    final result = scanFilenameDates([
      FilenameDateAsset(id: '1', name: 'IMG_20240102_153045.jpg', createdAt: DateTime(2020, 1, 1, 8), isRemote: true),
    ], builtinFilenameDatePatterns);
    expect(result.groups.map((group) => group.pattern.id), ['camera-ymdhms']);
  });

  test('hides already-correct patterns and photos when dates to fix is the default filter', () {
    final result = scanFilenameDates([
      FilenameDateAsset(
        id: 'keep',
        name: '20261218 already.jpg',
        createdAt: DateTime(2026, 12, 18, 9, 30),
        isRemote: true,
      ),
      FilenameDateAsset(id: 'fix', name: '20261219 change.jpg', createdAt: DateTime(2020, 1, 1, 8), isRemote: true),
    ], [compact]);
    expect(visibleFilenameDateGroups(result, datesToFixOnly: true), hasLength(1));
    expect(visibleFilenameDateCandidates(result.groups.single, datesToFixOnly: true).map((c) => c.asset.id), ['fix']);
    expect(visibleFilenameDateCandidates(result.groups.single, datesToFixOnly: false), hasLength(2));
  });

  test('kept current photos are not pending after reload decisions are applied', () {
    final decisions = FilenameDateReviewDecisions(keptCurrentKeys: {'remote:fix'});
    final result = scanFilenameDates(
      [FilenameDateAsset(id: 'fix', name: '20261218 change.jpg', createdAt: DateTime(2020, 1, 1, 8), isRemote: true)],
      [compact],
      decisions: decisions,
    );
    expect(result.groups.single.candidates.single.keptCurrent, isTrue);
    expect(result.groups.single.pendingCandidates, isEmpty);
    expect(filenameDateMatchLines(result.groups.single).single.skipped, isTrue);
  });

  test('reads and writes the default unmatched description pattern', () {
    final written = formatFilenameDateDescription(
      defaultFilenameDateDescriptionPattern,
      DateTime(2026, 12, 18),
      'photo de mamie.jpg',
    );
    expect(written, '261218 photo de mamie.jpg');
    expect(parseFilenameDateDescription(defaultFilenameDateDescriptionPattern, written), DateTime(2026, 12, 18));
    expect(
      prependFilenameDateDescription(written, 'Existing caption'),
      '261218 photo de mamie.jpg\nExisting caption',
    );
  });

  test('marks unmatched photos already correct when the description date matches', () {
    final result = scanFilenameDates(
      [
        FilenameDateAsset(
          id: '1',
          name: 'holiday.jpg',
          createdAt: DateTime(2026, 12, 18, 9),
          description: '261218 holiday.jpg',
          isRemote: true,
        ),
      ],
      builtinFilenameDatePatterns,
      descriptionPattern: defaultFilenameDateDescriptionPattern,
    );
    expect(result.unmatched.single.alreadyCorrect, isTrue);
    expect(visibleFilenameDateUnmatched(result.unmatched, datesToFixOnly: true), isEmpty);
  });

  test('holds ambiguous day-month names until a library choice is saved', () {
    final assets = [
      FilenameDateAsset(id: '1', name: '05-06-2026 mamie.jpg', createdAt: DateTime(2020, 1, 1, 8), isRemote: true),
    ];
    final pending = scanFilenameDates(assets, builtinFilenameDatePatterns);
    expect(pending.ambiguousDayMonth, hasLength(1));
    expect(pending.groups, isEmpty);

    final chosen = scanFilenameDates(
      assets,
      builtinFilenameDatePatterns,
      decisions: const FilenameDateReviewDecisions(dayMonthPreference: 'day-first'),
    );
    expect(chosen.groups.single.pattern.id, 'day-first');
    expect(chosen.groups.single.candidates.single.match.day, 5);
    expect(chosen.groups.single.candidates.single.match.month, 6);
  });

  test('compiles YY, YYYY, DD, MM, HH, and the second MM into a matcher', () {
    final regex = filenameDateTokensToRegex('IMG_YYYYMMDD_HHMMSS');
    expect(regex, isNotNull);
    final pattern = FilenameDatePattern(id: 'custom', label: 'IMG_YYYYMMDD_HHMMSS', regex: regex!, builtin: false);
    final match = matchFilenameDate('IMG_20261218_091530.jpg', pattern);
    expect(match?.year, 2026);
    expect(match?.month, 12);
    expect(match?.day, 18);
    expect(match?.hour, 9);
    expect(match?.minute, 15);
    expect(match?.second, 30);
  });

  test('reads a two-digit YY year from a token pattern', () {
    final regex = filenameDateTokensToRegex('YYMMDD');
    final pattern = FilenameDatePattern(id: 'yy', label: 'YYMMDD', regex: regex!, builtin: false);
    final match = matchFilenameDate('261218 photo.jpg', pattern);
    expect(match?.year, 2026);
    expect(match?.month, 12);
    expect(match?.day, 18);
  });

  test('inserts a date token at the cursor', () {
    final inserted = insertFilenameDateTokenAt(text: 'YYYY--DD', start: 5, end: 5, token: 'MM');
    expect(inserted.text, 'YYYY-MM-DD');
    expect(inserted.cursor, 7);
  });

  test('inserts a named year group and places the cursor inside it', () {
    final inserted = insertFilenameDateTokenAt(
      text: r'\d{2}',
      start: 0,
      end: 0,
      token: '(?<year>)',
      cursorBack: 1,
    );
    expect(inserted.text, r'(?<year>)\d{2}');
    expect(inserted.cursor, 8);
  });

  test('editor insert buttons expose regex pieces instead of YY MM tokens', () {
    expect(
      filenameDateRegexInserts.map((insert) => insert.label),
      [
        r'\d',
        '{2}',
        '(?<year>)',
        '(?<month>)',
        '(?<day>)',
        '(?<hour>)',
        '(?<minute>)',
        '(?<second>)',
        r'(?<!\d)',
        r'(?!\d)',
      ],
    );
  });

  test('rejects token patterns and accepts raw regex with named groups', () {
    expect(compileFilenameDatePatternInput('YYMMDD'), isNull);
    expect(filenameDatePatternInputIsValid('YYMMDD'), isFalse);
    expect(filenameDatePatternInputIsValid('DD-MM-YYYY'), isFalse);
    const raw = r'(?<year>\d{2})(?<month>\d{2})(?<day>\d{2})';
    expect(compileFilenameDatePatternInput(raw), raw);
    expect(filenameDatePatternInputIsValid(raw), isTrue);
    final match = matchFilenameDate(
      '030123  confiture.png',
      const FilenameDatePattern(id: 'saved', label: raw, regex: raw, builtin: false),
    );
    expect(match?.year, 2003);
    expect(match?.month, 1);
    expect(match?.day, 23);
  });

  test('migrates a saved YYMMDD token pattern to equivalent raw regex', () {
    final migrated = migrateFilenameDateStoredPattern(label: 'YYMMDD', regex: 'YYMMDD');
    expect(migrated.regex, filenameDateTokensToRegex('YYMMDD'));
    expect(filenameDatePatternInputIsValid(migrated.regex), isTrue);
    final match = matchFilenameDate(
      '030123  confiture.png',
      FilenameDatePattern(id: 'saved', label: migrated.label, regex: migrated.regex, builtin: false),
    );
    expect(match?.year, 2003);
    expect(match?.month, 1);
    expect(match?.day, 23);

    final alreadyCompiled = migrateFilenameDateStoredPattern(
      label: 'YYMMDD',
      regex: filenameDateTokensToRegex('YYMMDD')!,
    );
    expect(alreadyCompiled.regex, filenameDateTokensToRegex('YYMMDD'));
    expect(alreadyCompiled.label, filenameDateTokensToRegex('YYMMDD'));
  });

  test('reads YYMMDD from the first six digits of an eight-digit filename date', () {
    final regex = filenameDateTokensToRegex('YYMMDD')!;
    final match = matchFilenameDate(
      'lesrepliquesofficiel-03072024-0001.mp4',
      FilenameDatePattern(id: 'yy', label: 'YYMMDD', regex: regex, builtin: false),
    );
    expect(match?.year, 2003);
    expect(match?.month, 7);
    expect(match?.day, 20);
  });

  test('bounded six-digit regex leaves an eight-digit filename date unmatched', () {
    const regex = r'(?<!\d)(?<year>\d{2})(?<month>\d{2})(?<day>\d{2})(?!\d)';
    expect(
      matchFilenameDate(
        'lesrepliquesofficiel-03072024-0001.mp4',
        const FilenameDatePattern(id: 'bounded', label: 'bounded', regex: regex, builtin: false),
      ),
      isNull,
    );
  });

  test('opens the pattern editor on the stored regex', () {
    expect(
      filenameDateRegexToTokens(r'(?<year>\d{4})(?<month>\d{2})(?<day>\d{2})'),
      'YYYYMMDD',
    );
    expect(
      filenameDatePatternEditorText(label: 'YYYY-MM-DD', regex: r'(?<year>\d{4})-(?<month>\d{2})-(?<day>\d{2})'),
      r'(?<year>\d{4})-(?<month>\d{2})-(?<day>\d{2})',
    );
    expect(
      filenameDatePatternEditorText(
        label: 'YYYYMMDD',
        regex: r'(?<!\d)(?<year>(?:19|20)\d{2})(?<month>0[1-9]|1[0-2])(?<day>0[1-9]|[12]\d|3[01])(?!\d)',
      ),
      r'(?<!\d)(?<year>(?:19|20)\d{2})(?<month>0[1-9]|1[0-2])(?<day>0[1-9]|[12]\d|3[01])(?!\d)',
    );
  });

  test('builtin filename date patterns still match their sample names', () {
    expect(matchFilenameDate('IMG_20240102_153045.jpg', builtinFilenameDatePatterns[0])?.year, 2024);
    expect(matchFilenameDate('IMG-20261218-WA0001.jpg', builtinFilenameDatePatterns[1])?.month, 12);
    expect(matchFilenameDate('2026-12-18 photo.jpg', builtinFilenameDatePatterns[2])?.day, 18);
    expect(matchFilenameDate('20261218 photo de mamie.jpg', builtinFilenameDatePatterns[3])?.year, 2026);
    expect(matchFilenameDate('18-12-2026 mamie.jpg', builtinFilenameDatePatterns[4])?.day, 18);
  });

  test('keeps already matching calendar dates hidden and never treats a rename as required', () {
    final result = scanFilenameDates([
      FilenameDateAsset(
        id: '1',
        name: '20261218 photo de mamie.jpg',
        createdAt: DateTime(2026, 12, 18, 21, 45),
        isRemote: true,
      ),
    ], [compact]);
    expect(visibleFilenameDateCandidates(result.groups.single, datesToFixOnly: true), isEmpty);
    expect(result.groups.single.candidates.single.asset.name, '20261218 photo de mamie.jpg');
  });
}
