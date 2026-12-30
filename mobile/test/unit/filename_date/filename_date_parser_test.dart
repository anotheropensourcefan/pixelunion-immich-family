import 'package:flutter_test/flutter_test.dart';
import 'package:immich_mobile/domain/filename_date/filename_date_apply.dart';
import 'package:immich_mobile/domain/filename_date/filename_date_parser.dart';
import 'package:immich_mobile/domain/filename_date/filename_date_pattern.dart';
import 'package:immich_mobile/domain/filename_date/filename_date_scanner.dart';

void main() {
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
      FilenameDateAsset(id: '1', name: '20261218 photo de mamie.jpg', createdAt: DateTime(2020, 1, 1, 8), isRemote: true),
      FilenameDateAsset(id: '2', name: 'IMG_20240102_153045.jpg', createdAt: DateTime(2020, 1, 1, 8), isRemote: true),
      FilenameDateAsset(id: '3', name: 'holiday.jpg', createdAt: DateTime(2020, 1, 1, 8), isRemote: true),
    ];

    final result = scanFilenameDates(assets, builtinFilenameDatePatterns);
    expect(result.groups.map((group) => group.pattern.id), containsAll(['compact-ymd', 'camera-ymdhms']));
    expect(result.unmatched.map((asset) => asset.name), ['holiday.jpg']);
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
  });

  test('uses filename time when present and keeps current time of day otherwise', () {
    final camera = builtinFilenameDatePatterns.firstWhere((pattern) => pattern.id == 'camera-ymdhms');
    final timed = matchFilenameDate('IMG_20261218_091530.jpg', camera);
    expect(timed?.hasTime, isTrue);
    expect(proposeFilenameDateTime(timed!, DateTime(2020, 1, 1, 8, 15, 22)), DateTime(2026, 12, 18, 9, 15, 30));

    final compactMatch = matchFilenameDate('20261218 photo de mamie.jpg', compact);
    expect(
      proposeFilenameDateTime(compactMatch!, DateTime(2020, 1, 1, 8, 15, 22)),
      DateTime(2026, 12, 18, 8, 15, 22),
    );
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
}
