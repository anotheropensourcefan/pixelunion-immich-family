import 'dart:async';

import 'package:auto_route/auto_route.dart';
import 'package:flutter/material.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:immich_mobile/domain/filename_date/filename_date_parser.dart';
import 'package:immich_mobile/domain/filename_date/filename_date_pattern.dart';
import 'package:immich_mobile/domain/filename_date/filename_date_review.dart';
import 'package:immich_mobile/domain/filename_date/filename_date_scanner.dart';
import 'package:immich_mobile/domain/models/asset/base_asset.model.dart';
import 'package:immich_mobile/extensions/build_context_extensions.dart';
import 'package:immich_mobile/generated/translations.g.dart';
import 'package:immich_mobile/presentation/widgets/filename_date/filename_date_widgets.dart';
import 'package:immich_mobile/presentation/widgets/images/thumbnail.widget.dart';
import 'package:immich_mobile/providers/infrastructure/filename_date_repair.provider.dart';
import 'package:immich_mobile/providers/infrastructure/readonly_mode.provider.dart';
import 'package:immich_mobile/providers/infrastructure/toast.provider.dart';
import 'package:immich_mobile/providers/user.provider.dart';
import 'package:immich_mobile/routing/router.dart';
import 'package:immich_mobile/utils/error_handler.dart';
import 'package:immich_mobile/widgets/common/confirm_dialog.dart';
import 'package:immich_mobile/widgets/common/date_time_picker.dart';

enum _PatternViewMode { list, grid }

enum _DateGrouping { current, filename }

@RoutePage()
class FilenameDatePatternPage extends ConsumerStatefulWidget {
  const FilenameDatePatternPage({super.key, required this.patternId});

  final String patternId;

  @override
  ConsumerState<FilenameDatePatternPage> createState() => _FilenameDatePatternPageState();
}

class _FilenameDatePatternPageState extends ConsumerState<FilenameDatePatternPage> {
  _PatternViewMode _viewMode = _PatternViewMode.list;
  _DateGrouping _grouping = _DateGrouping.current;
  final Set<String> _selected = {};
  final Map<String, BaseAsset> _previewByKey = {};
  bool _busy = false;

  FilenameDatePatternGroup? get _group => ref.read(filenameDateRepairProvider.notifier).groupById(widget.patternId);

  List<FilenameDateCandidate> get _visible {
    final group = _group;
    if (group == null) {
      return const [];
    }
    return visibleFilenameDateCandidates(group, datesToFixOnly: ref.read(filenameDateRepairProvider).datesToFixOnly);
  }

  Future<void> _rescan() async {
    final user = ref.read(currentUserProvider);
    if (user == null) {
      return;
    }
    await ref.read(filenameDateRepairProvider.notifier).scan(user.id);
  }

  Future<void> _ensurePreviews(List<FilenameDateCandidate> candidates) async {
    final missing = [
      for (final candidate in candidates)
        if (!_previewByKey.containsKey(candidate.asset.key)) candidate.asset,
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

  Future<bool> _confirm(String content) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => ConfirmDialog(
        title: context.t.filename_date_repair_short_title,
        content: content,
        ok: context.t.confirm,
      ),
    );
    return confirmed == true;
  }

  Future<void> _writeCandidates(List<FilenameDateCandidate> candidates, {DateTime? override}) async {
    if (candidates.isEmpty || ref.read(readonlyModeProvider)) {
      return;
    }
    if (!await _confirm(context.t.filename_date_repair_confirm_write(count: candidates.length))) {
      return;
    }

    setState(() => _busy = true);
    try {
      final count = await ref.read(filenameDateRepairServiceProvider).applyCandidates(candidates, override: override);
      if (mounted) {
        ref.read(toastServiceProvider).success(context.t.filename_date_repair_applied(count: count));
      }
      await _rescan();
      _selected.clear();
    } catch (error, stack) {
      handleError(error, stack: stack, description: 'Failed to apply filename dates');
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _keepCurrent(List<FilenameDateCandidate> candidates) async {
    if (candidates.isEmpty) {
      return;
    }
    await ref.read(filenameDateRepairServiceProvider).keepCurrent(candidates.map((candidate) => candidate.asset));
    await _rescan();
    setState(_selected.clear);
  }

  Future<void> _editDateThenWrite(List<FilenameDateCandidate> candidates) async {
    if (candidates.isEmpty) {
      return;
    }
    final picked = await showDateTimePicker(context: context, initialDateTime: candidates.first.proposedAt);
    if (picked == null) {
      return;
    }
    await _writeCandidates(candidates, override: DateTime.parse(picked));
  }

  Future<void> _acceptAll() async {
    final pending = _group?.pendingCandidates ?? const <FilenameDateCandidate>[];
    await _writeCandidates(pending);
    if (mounted) {
      await context.maybePop();
    }
  }

  Future<void> _reject() async {
    await ref.read(filenameDateRepairServiceProvider).rejectPattern(widget.patternId);
    await _rescan();
    if (mounted) {
      await context.maybePop();
    }
  }

  Future<void> _editPattern() async {
    final group = _group;
    if (group == null) {
      return;
    }
    final controller = TextEditingController(text: group.pattern.regex);
    final edited = await showDialog<String>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: Text(context.t.filename_date_repair_edit_regex),
          content: TextField(
            controller: controller,
            maxLines: 4,
            decoration: InputDecoration(hintText: context.t.filename_date_repair_regex_hint),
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
    if (edited == null || edited == group.pattern.regex) {
      return;
    }
    if (!customRegexHasRequiredGroups(edited) || tryCompileFilenameDateRegex(edited) == null) {
      if (mounted) {
        ref.read(toastServiceProvider).error(context.t.filename_date_repair_invalid_regex);
      }
      return;
    }

    final service = ref.read(filenameDateRepairServiceProvider);
    final pattern = group.pattern.copyWith(regex: edited, label: edited, builtin: false);
    final patterns = service.loadPatterns().map((item) => item.id == pattern.id ? pattern : item).toList();
    if (patterns.every((item) => item.id != pattern.id)) {
      patterns.add(pattern);
    }
    await service.saveCustomPatterns(patterns);
    await _rescan();
  }

  Future<void> _openViewer(int index) async {
    final candidates = _visible;
    await _ensurePreviews(candidates);
    if (!mounted) {
      return;
    }
    await context.pushRoute(
      FilenameDateViewerRoute(
        patternId: widget.patternId,
        initialIndex: index,
        unmatched: false,
        assetKey: candidates[index].asset.key,
      ),
    );
    await _rescan();
  }

  @override
  Widget build(BuildContext context) {
    final repair = ref.watch(filenameDateRepairProvider);
    final group = ref.read(filenameDateRepairProvider.notifier).groupById(widget.patternId);
    final candidates = group == null
        ? const <FilenameDateCandidate>[]
        : visibleFilenameDateCandidates(group, datesToFixOnly: repair.datesToFixOnly);
    final showGrid = _viewMode == _PatternViewMode.grid;
    final selectedCandidates = candidates.where((candidate) => _selected.contains(candidate.asset.key)).toList();
    final readonly = ref.watch(readonlyModeProvider);

    if (showGrid) {
      unawaited(_ensurePreviews(candidates));
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(group?.pattern.label ?? context.t.filename_date_repair_short_title),
        actions: [
          if (showGrid)
            TextButton(
              onPressed: () {
                setState(() {
                  _grouping = _grouping == _DateGrouping.current ? _DateGrouping.filename : _DateGrouping.current;
                });
              },
              child: Text(
                _grouping == _DateGrouping.current
                    ? context.t.filename_date_repair_group_current
                    : context.t.filename_date_repair_group_filename,
              ),
            ),
          IconButton(
            tooltip: showGrid ? context.t.filename_date_repair_view_list : context.t.filename_date_repair_view_grid,
            onPressed: candidates.isEmpty
                ? null
                : () => setState(() {
                    _viewMode = showGrid ? _PatternViewMode.list : _PatternViewMode.grid;
                  }),
            icon: Icon(showGrid ? Icons.view_list_outlined : Icons.grid_view_outlined),
          ),
        ],
      ),
      body: group == null
          ? Center(child: Text(context.t.filename_date_repair_grid_empty))
          : Column(
              children: [
                FilenameDateFilterBar(
                  datesToFixOnly: repair.datesToFixOnly,
                  onChanged: ref.read(filenameDateRepairProvider.notifier).setDatesToFixOnly,
                ),
                if (_selected.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: Wrap(
                      spacing: 8,
                      children: [
                        TextButton(
                          onPressed: _busy ? null : () => unawaited(_keepCurrent(selectedCandidates)),
                          child: Text(context.t.filename_date_repair_keep_current),
                        ),
                        TextButton(
                          onPressed: readonly || _busy ? null : () => unawaited(_writeCandidates(selectedCandidates)),
                          child: Text(context.t.filename_date_repair_use_filename),
                        ),
                        TextButton(
                          onPressed: readonly || _busy ? null : () => unawaited(_editDateThenWrite(selectedCandidates)),
                          child: Text(context.t.edit_date_and_time),
                        ),
                      ],
                    ),
                  ),
                Expanded(
                  child: candidates.isEmpty
                      ? Center(child: Text(context.t.filename_date_repair_grid_empty))
                      : showGrid
                      ? _buildGrid(candidates)
                      : _buildList(candidates, group.pattern),
                ),
              ],
            ),
      bottomNavigationBar: group == null || readonly
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  alignment: WrapAlignment.center,
                  children: [
                    FilledButton(
                      onPressed: _busy || group.pendingCandidates.isEmpty ? null : () => unawaited(_acceptAll()),
                      child: Text(context.t.filename_date_repair_accept_all),
                    ),
                    OutlinedButton(
                      onPressed: _busy ? null : () => unawaited(_editPattern()),
                      child: Text(context.t.filename_date_repair_edit_pattern),
                    ),
                    TextButton(
                      onPressed: _busy ? null : () => unawaited(_reject()),
                      child: Text(context.t.filename_date_repair_reject_pattern),
                    ),
                  ],
                ),
              ),
            ),
    );
  }

  Widget _buildList(List<FilenameDateCandidate> candidates, FilenameDatePattern pattern) {
    return ListView.builder(
      itemCount: candidates.length,
      itemBuilder: (context, index) {
        final candidate = candidates[index];
        final selected = _selected.contains(candidate.asset.key);
        return ListTile(
          selected: selected,
          title: FilenameDateLines(
            filename: candidate.asset.name,
            pattern: pattern,
            currentAt: filenameDateDisplayDateTime(candidate.asset),
            proposedAt: candidate.proposedAt,
            alreadyCorrect: candidate.alreadyMatches,
            keptCurrent: candidate.keptCurrent,
          ),
          onTap: () {
            if (_selected.isNotEmpty) {
              setState(() {
                if (!_selected.add(candidate.asset.key)) {
                  _selected.remove(candidate.asset.key);
                }
              });
              return;
            }
            unawaited(_openViewer(index));
          },
          onLongPress: () => setState(() => _selected.add(candidate.asset.key)),
        );
      },
    );
  }

  Widget _buildGrid(List<FilenameDateCandidate> candidates) {
    if (_previewByKey.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }

    final grouped = <DateTime, List<int>>{};
    for (var i = 0; i < candidates.length; i++) {
      final candidate = candidates[i];
      final source = _grouping == _DateGrouping.filename
          ? candidate.proposedAt
          : (filenameDateDisplayDateTime(candidate.asset) ?? candidate.proposedAt);
      final day = DateTime(source.year, source.month, source.day);
      (grouped[day] ??= <int>[]).add(i);
    }
    final days = grouped.keys.toList()..sort((a, b) => b.compareTo(a));

    return ListView.builder(
      itemCount: days.length,
      itemBuilder: (context, dayIndex) {
        final day = days[dayIndex];
        final indexes = grouped[day]!;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: Text(formatFilenameDateDisplay(context, day), style: context.textTheme.titleSmall),
            ),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              padding: const EdgeInsets.symmetric(horizontal: 8),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 3,
                crossAxisSpacing: 8,
                mainAxisSpacing: 8,
              ),
              itemCount: indexes.length,
              itemBuilder: (context, gridIndex) {
                final index = indexes[gridIndex];
                final candidate = candidates[index];
                final preview = _previewByKey[candidate.asset.key];
                final selected = _selected.contains(candidate.asset.key);
                return InkWell(
                  onTap: () {
                    if (_selected.isNotEmpty) {
                      setState(() {
                        if (!_selected.add(candidate.asset.key)) {
                          _selected.remove(candidate.asset.key);
                        }
                      });
                      return;
                    }
                    unawaited(_openViewer(index));
                  },
                  onLongPress: () => setState(() => _selected.add(candidate.asset.key)),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      border: selected ? Border.all(color: context.colorScheme.primary, width: 2) : null,
                    ),
                    child: preview == null ? const ColoredBox(color: Colors.black12) : Thumbnail.fromAsset(asset: preview),
                  ),
                );
              },
            ),
          ],
        );
      },
    );
  }
}
