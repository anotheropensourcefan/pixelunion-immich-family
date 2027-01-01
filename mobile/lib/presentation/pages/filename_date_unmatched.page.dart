import 'dart:async';

import 'package:auto_route/auto_route.dart';
import 'package:flutter/material.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:immich_mobile/domain/filename_date/filename_date_description.dart';
import 'package:immich_mobile/domain/filename_date/filename_date_parser.dart';
import 'package:immich_mobile/domain/filename_date/filename_date_pattern.dart';
import 'package:immich_mobile/domain/filename_date/filename_date_review.dart';
import 'package:immich_mobile/domain/filename_date/filename_date_scanner.dart';
import 'package:immich_mobile/domain/models/asset/base_asset.model.dart';
import 'package:immich_mobile/extensions/build_context_extensions.dart';
import 'package:immich_mobile/generated/translations.g.dart';
import 'package:immich_mobile/presentation/widgets/filename_date/filename_date_widgets.dart';
import 'package:immich_mobile/presentation/widgets/images/thumbnail.widget.dart';
import 'package:immich_mobile/providers/infrastructure/album.provider.dart';
import 'package:immich_mobile/providers/infrastructure/filename_date_repair.provider.dart';
import 'package:immich_mobile/providers/infrastructure/readonly_mode.provider.dart';
import 'package:immich_mobile/providers/infrastructure/toast.provider.dart';
import 'package:immich_mobile/providers/user.provider.dart';
import 'package:immich_mobile/routing/router.dart';
import 'package:immich_mobile/utils/error_handler.dart';
import 'package:immich_mobile/widgets/common/confirm_dialog.dart';
import 'package:immich_mobile/widgets/common/date_time_picker.dart';
import 'package:immich_mobile/widgets/common/search_field.dart';
import 'package:immich_mobile/widgets/search/search_filter/search_filter_chip.dart';

enum _UnmatchedViewMode { list, grid }

@RoutePage()
class FilenameDateUnmatchedPage extends ConsumerStatefulWidget {
  const FilenameDateUnmatchedPage({super.key});

  @override
  ConsumerState<FilenameDateUnmatchedPage> createState() => _FilenameDateUnmatchedPageState();
}

class _FilenameDateUnmatchedPageState extends ConsumerState<FilenameDateUnmatchedPage> {
  _UnmatchedViewMode _viewMode = _UnmatchedViewMode.list;
  final _search = TextEditingController();
  final Set<String> _selected = {};
  final Map<String, BaseAsset> _previewByKey = {};
  AssetType? _mediaType;
  bool _favoritesOnly = false;
  bool _archiveOnly = false;
  String? _albumId;
  DateTimeRange? _dateRange;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    unawaited(ref.read(remoteAlbumProvider.notifier).refresh());
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _rescan() async {
    final user = ref.read(currentUserProvider);
    if (user == null) {
      return;
    }
    await ref.read(filenameDateRepairProvider.notifier).scan(user.id);
  }

  List<FilenameDateUnmatchedItem> _filtered(List<FilenameDateUnmatchedItem> items) {
    final query = _search.text.trim().toLowerCase();
    return items.where((item) {
      final asset = item.asset;
      if (query.isNotEmpty && !asset.name.toLowerCase().contains(query)) {
        return false;
      }
      if (_mediaType != null && asset.type != _mediaType) {
        return false;
      }
      if (_favoritesOnly && !asset.isFavorite) {
        return false;
      }
      if (_archiveOnly && asset.visibility != AssetVisibility.archive) {
        return false;
      }
      if (_albumId != null && !asset.albumIds.contains(_albumId)) {
        return false;
      }
      if (_dateRange != null) {
        final current = filenameDateDisplayDateTime(asset);
        if (current == null || current.isBefore(_dateRange!.start) || current.isAfter(_dateRange!.end)) {
          return false;
        }
      }
      return true;
    }).toList();
  }

  Future<void> _ensurePreviews(List<FilenameDateUnmatchedItem> items) async {
    final missing = [
      for (final item in items)
        if (!_previewByKey.containsKey(item.asset.key)) item.asset,
    ];
    if (missing.isEmpty) {
      return;
    }
    final preview = await ref.read(filenameDateRepairServiceProvider).loadPreviewAssets(missing);
    if (!mounted) {
      return;
    }
    setState(() {
      for (final asset in preview) {
        final key = switch (asset) {
          RemoteAsset(:final id) => 'remote:$id',
          LocalAsset(:final id) => 'local:$id',
        };
        _previewByKey[key] = asset;
      }
    });
  }

  Future<String?> _ensureDescriptionPattern(FilenameDateAsset sample, DateTime date) async {
    final service = ref.read(filenameDateRepairServiceProvider);
    final saved = service.loadDescriptionPattern();
    if (saved != null) {
      return saved;
    }

    final controller = TextEditingController(text: defaultFilenameDateDescriptionPattern);
    final pattern = await showDialog<String>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: Text(context.t.filename_date_repair_description_pattern_title),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(context.t.filename_date_repair_description_pattern_hint),
              const SizedBox(height: 8),
              TextField(controller: controller),
              const SizedBox(height: 8),
              Text(
                formatFilenameDateDescription(controller.text, date, sample.name),
                style: context.textTheme.bodySmall,
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(context.t.cancel)),
            TextButton(
              onPressed: () => Navigator.of(context).pop(controller.text.trim()),
              child: Text(context.t.confirm),
            ),
          ],
        );
      },
    );
    controller.dispose();
    if (pattern == null || pattern.isEmpty || !mounted) {
      return null;
    }

    final remember = await showDialog<bool>(
      context: context,
      builder: (_) => ConfirmDialog(
        title: context.t.filename_date_repair_description_pattern_title,
        content: context.t.filename_date_repair_description_pattern_remember,
        ok: context.t.confirm,
      ),
    );
    if (remember == true) {
      await service.saveDescriptionPattern(pattern);
    }
    return pattern;
  }

  Future<void> _setDate(List<FilenameDateUnmatchedItem> items) async {
    if (items.isEmpty || ref.read(readonlyModeProvider)) {
      return;
    }
    final initial = filenameDateDisplayDateTime(items.first.asset) ?? DateTime.now();
    final picked = await showDateTimePicker(context: context, initialDateTime: initial);
    if (picked == null || !mounted) {
      return;
    }
    final dateTime = DateTime.parse(picked);
    final pattern = await _ensureDescriptionPattern(items.first.asset, dateTime);
    if (pattern == null) {
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => ConfirmDialog(
        title: context.t.filename_date_repair_short_title,
        content: context.t.filename_date_repair_confirm_write(count: items.length),
        ok: context.t.confirm,
      ),
    );
    if (confirmed != true) {
      return;
    }

    setState(() => _busy = true);
    try {
      final service = ref.read(filenameDateRepairServiceProvider);
      for (final item in items) {
        await service.applyUnmatchedDate(asset: item.asset, dateTime: dateTime, descriptionPattern: pattern);
      }
      if (mounted) {
        ref.read(toastServiceProvider).success(context.t.filename_date_repair_applied(count: items.length));
      }
      await _rescan();
      setState(_selected.clear);
    } catch (error, stack) {
      handleError(error, stack: stack, description: 'Failed to set unmatched filename dates');
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _buildPattern(FilenameDateUnmatchedItem item) async {
    final built = await showDialog<FilenameDatePattern>(
      context: context,
      builder: (_) => _PatternBuilderDialog(filename: item.asset.name),
    );
    if (built == null) {
      return;
    }
    final service = ref.read(filenameDateRepairServiceProvider);
    await service.saveCustomPatterns([...service.loadPatterns().where((pattern) => !pattern.builtin), built]);
    await _rescan();
  }

  Future<void> _openViewer(FilenameDateUnmatchedItem item, int index) async {
    await context.pushRoute(
      FilenameDateViewerRoute(patternId: '', initialIndex: index, unmatched: true, assetKey: item.asset.key),
    );
    await _rescan();
  }

  @override
  Widget build(BuildContext context) {
    final repair = ref.watch(filenameDateRepairProvider);
    final unmatched = visibleFilenameDateUnmatched(
      repair.scan?.unmatched ?? const [],
      datesToFixOnly: repair.datesToFixOnly,
    );
    final items = _filtered(unmatched);
    final selectedItems = items.where((item) => _selected.contains(item.asset.key)).toList();
    final showGrid = _viewMode == _UnmatchedViewMode.grid;
    final albums = ref.watch(remoteAlbumProvider).albums;
    final readonly = ref.watch(readonlyModeProvider);

    if (showGrid) {
      unawaited(_ensurePreviews(items));
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(context.t.filename_date_repair_unmatched),
        actions: [
          IconButton(
            tooltip: showGrid ? context.t.filename_date_repair_view_list : context.t.filename_date_repair_view_grid,
            onPressed: items.isEmpty
                ? null
                : () => setState(() {
                    _viewMode = showGrid ? _UnmatchedViewMode.list : _UnmatchedViewMode.grid;
                  }),
            icon: Icon(showGrid ? Icons.view_list_outlined : Icons.grid_view_outlined),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: SearchField(
              hintText: context.t.search_by_filename,
              controller: _search,
              onChanged: (_) => setState(() {}),
            ),
          ),
          FilenameDateFilterBar(
            datesToFixOnly: repair.datesToFixOnly,
            onChanged: ref.read(filenameDateRepairProvider.notifier).setDatesToFixOnly,
          ),
          SizedBox(
            height: 50,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                SearchFilterChip(
                  icon: Icons.video_collection_outlined,
                  label: context.t.search_filter_media_type,
                  currentFilter: _mediaType == null ? null : Text(_mediaType == AssetType.video ? context.t.videos : context.t.photos),
                  onTap: () async {
                    final next = await showModalBottomSheet<AssetType?>(
                      context: context,
                      builder: (context) => Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          ListTile(title: Text(context.t.all), onTap: () => Navigator.pop(context)),
                          ListTile(
                            title: Text(context.t.photos),
                            onTap: () => Navigator.pop(context, AssetType.image),
                          ),
                          ListTile(
                            title: Text(context.t.videos),
                            onTap: () => Navigator.pop(context, AssetType.video),
                          ),
                        ],
                      ),
                    );
                    setState(() => _mediaType = next);
                  },
                ),
                SearchFilterChip(
                  icon: Icons.favorite_outline,
                  label: context.t.favorites,
                  currentFilter: _favoritesOnly ? Text(context.t.favorites) : null,
                  onTap: () => setState(() => _favoritesOnly = !_favoritesOnly),
                ),
                SearchFilterChip(
                  icon: Icons.archive_outlined,
                  label: context.t.archive,
                  currentFilter: _archiveOnly ? Text(context.t.archive) : null,
                  onTap: () async {
                    final user = ref.read(currentUserProvider);
                    final next = !_archiveOnly;
                    setState(() => _archiveOnly = next);
                    if (user != null) {
                      await ref.read(filenameDateRepairProvider.notifier).setIncludeArchive(user.id, next);
                    }
                  },
                ),
                SearchFilterChip(
                  icon: Icons.photo_album_outlined,
                  label: context.t.albums,
                  currentFilter: _albumId == null
                      ? null
                      : Text(albums.where((album) => album.id == _albumId).map((album) => album.name).firstOrNull ?? ''),
                  onTap: () async {
                    final next = await showModalBottomSheet<String?>(
                      context: context,
                      builder: (context) => ListView(
                        children: [
                          ListTile(title: Text(context.t.all), onTap: () => Navigator.pop(context)),
                          for (final album in albums)
                            ListTile(title: Text(album.name), onTap: () => Navigator.pop(context, album.id)),
                        ],
                      ),
                    );
                    setState(() => _albumId = next);
                  },
                ),
                SearchFilterChip(
                  icon: Icons.date_range_outlined,
                  label: context.t.search_filter_date,
                  currentFilter: _dateRange == null ? null : Text(formatFilenameDateDisplay(context, _dateRange!.start)),
                  onTap: () async {
                    final next = await showDateRangePicker(
                      context: context,
                      firstDate: DateTime(1800),
                      lastDate: DateTime(2100),
                    );
                    setState(() => _dateRange = next);
                  },
                ),
              ],
            ),
          ),
          if (_selected.isNotEmpty)
            TextButton(
              onPressed: readonly || _busy ? null : () => unawaited(_setDate(selectedItems)),
              child: Text(context.t.edit_date_and_time),
            ),
          Expanded(
            child: items.isEmpty
                ? Center(child: Text(context.t.filename_date_repair_unmatched_none))
                : showGrid
                ? _buildGrid(items)
                : _buildList(items, readonly),
          ),
        ],
      ),
    );
  }

  Widget _buildList(List<FilenameDateUnmatchedItem> items, bool readonly) {
    return ListView.builder(
      itemCount: items.length,
      itemBuilder: (context, index) {
        final item = items[index];
        return ListTile(
          selected: _selected.contains(item.asset.key),
          title: FilenameDateLines(
            filename: item.asset.name,
            currentAt: filenameDateDisplayDateTime(item.asset),
            alreadyCorrect: item.alreadyCorrect,
            chosenAt: item.chosenAt ?? item.descriptionDate,
          ),
          trailing: IconButton(
            tooltip: context.t.filename_date_repair_build_pattern,
            onPressed: () => unawaited(_buildPattern(item)),
            icon: const Icon(Icons.edit_calendar_outlined),
          ),
          onTap: () {
            if (_selected.isNotEmpty) {
              setState(() {
                if (!_selected.add(item.asset.key)) {
                  _selected.remove(item.asset.key);
                }
              });
              return;
            }
            unawaited(_openViewer(item, index));
          },
          onLongPress: () => setState(() => _selected.add(item.asset.key)),
        );
      },
    );
  }

  Widget _buildGrid(List<FilenameDateUnmatchedItem> items) {
    return GridView.builder(
      padding: const EdgeInsets.all(8),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        crossAxisSpacing: 8,
        mainAxisSpacing: 8,
      ),
      itemCount: items.length,
      itemBuilder: (context, index) {
        final item = items[index];
        final preview = _previewByKey[item.asset.key];
        return InkWell(
          onTap: () => unawaited(_openViewer(item, index)),
          onLongPress: () => setState(() => _selected.add(item.asset.key)),
          child: preview == null ? const ColoredBox(color: Colors.black12) : Thumbnail.fromAsset(asset: preview),
        );
      },
    );
  }
}

class _PatternBuilderDialog extends StatefulWidget {
  const _PatternBuilderDialog({required this.filename});

  final String filename;

  @override
  State<_PatternBuilderDialog> createState() => _PatternBuilderDialogState();
}

class _PatternBuilderDialogState extends State<_PatternBuilderDialog> {
  late final TextEditingController _year;
  late final TextEditingController _month;
  late final TextEditingController _day;
  late final TextEditingController _hour;
  late final TextEditingController _minute;
  late final TextEditingController _second;

  @override
  void initState() {
    super.initState();
    _year = TextEditingController();
    _month = TextEditingController();
    _day = TextEditingController();
    _hour = TextEditingController();
    _minute = TextEditingController();
    _second = TextEditingController();
  }

  @override
  void dispose() {
    _year.dispose();
    _month.dispose();
    _day.dispose();
    _hour.dispose();
    _minute.dispose();
    _second.dispose();
    super.dispose();
  }

  ({int start, int end})? _range(TextEditingController controller) {
    final value = controller.text.trim();
    if (value.isEmpty) {
      return null;
    }
    final start = widget.filename.indexOf(value);
    if (start < 0) {
      return null;
    }
    return (start: start, end: start + value.length);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(context.t.filename_date_repair_build_pattern),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(widget.filename),
            TextField(controller: _year, decoration: InputDecoration(labelText: context.t.filename_date_repair_mark_year)),
            TextField(
              controller: _month,
              decoration: InputDecoration(labelText: context.t.filename_date_repair_mark_month),
            ),
            TextField(controller: _day, decoration: InputDecoration(labelText: context.t.filename_date_repair_mark_day)),
            TextField(controller: _hour, decoration: InputDecoration(labelText: context.t.filename_date_repair_mark_hour)),
            TextField(
              controller: _minute,
              decoration: InputDecoration(labelText: context.t.filename_date_repair_mark_minute),
            ),
            TextField(
              controller: _second,
              decoration: InputDecoration(labelText: context.t.filename_date_repair_mark_second),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(context.t.cancel)),
        TextButton(
          onPressed: () {
            final year = _range(_year);
            final month = _range(_month);
            final day = _range(_day);
            if (year == null || month == null || day == null) {
              return;
            }
            final hour = _range(_hour);
            final minute = _range(_minute);
            final second = _range(_second);
            try {
              final regex = buildFilenameDateRegexFromMarks(
                filename: widget.filename,
                yearStart: year.start,
                yearEnd: year.end,
                monthStart: month.start,
                monthEnd: month.end,
                dayStart: day.start,
                dayEnd: day.end,
                hourStart: hour?.start,
                hourEnd: hour?.end,
                minuteStart: minute?.start,
                minuteEnd: minute?.end,
                secondStart: second?.start,
                secondEnd: second?.end,
              );
              if (!customRegexHasRequiredGroups(regex) || tryCompileFilenameDateRegex(regex) == null) {
                return;
              }
              Navigator.pop(
                context,
                FilenameDatePattern(
                  id: 'custom-${DateTime.now().millisecondsSinceEpoch}',
                  label: widget.filename,
                  regex: regex,
                  builtin: false,
                ),
              );
            } on ArgumentError {
              return;
            }
          },
          child: Text(context.t.confirm),
        ),
      ],
    );
  }
}
