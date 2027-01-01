import 'dart:async';

import 'package:auto_route/auto_route.dart';
import 'package:flutter/material.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:immich_mobile/domain/filename_date/filename_date_parser.dart';
import 'package:immich_mobile/domain/filename_date/filename_date_pattern.dart';
import 'package:immich_mobile/domain/filename_date/filename_date_review.dart';
import 'package:immich_mobile/domain/filename_date/filename_date_scanner.dart';
import 'package:immich_mobile/domain/filename_date/filename_date_tokens.dart';
import 'package:immich_mobile/domain/models/asset/base_asset.model.dart';
import 'package:immich_mobile/extensions/build_context_extensions.dart';
import 'package:immich_mobile/generated/translations.g.dart';
import 'package:immich_mobile/presentation/widgets/filename_date/filename_date_pattern_editor.dart';
import 'package:immich_mobile/presentation/widgets/filename_date/filename_date_photo_grid.dart';
import 'package:immich_mobile/presentation/widgets/filename_date/filename_date_widgets.dart';
import 'package:immich_mobile/providers/infrastructure/filename_date_repair.provider.dart';
import 'package:immich_mobile/providers/infrastructure/readonly_mode.provider.dart';
import 'package:immich_mobile/providers/infrastructure/toast.provider.dart';
import 'package:immich_mobile/providers/user.provider.dart';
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

class _FilenameDatePatternPageState extends ConsumerState<FilenameDatePatternPage>
    with AutoRouteAwareStateMixin<FilenameDatePatternPage> {
  _PatternViewMode _viewMode = _PatternViewMode.list;
  _DateGrouping _grouping = _DateGrouping.current;
  final Set<String> _selected = {};
  List<BaseAsset> _gridSelected = const [];
  bool _busy = false;

  FilenameDatePatternGroup? get _group => ref.read(filenameDateRepairProvider.notifier).groupById(widget.patternId);

  List<FilenameDateCandidate> get _visible {
    final group = _group;
    if (group == null) {
      return const [];
    }
    return visibleFilenameDateCandidates(group, datesToFixOnly: ref.read(filenameDateRepairProvider).datesToFixOnly);
  }

  @override
  void didPopNext() {
    unawaited(_rescan());
  }

  Future<void> _rescan() async {
    final user = ref.read(currentUserProvider);
    if (user == null) {
      return;
    }
    await ref.read(filenameDateRepairProvider.notifier).scan(user.id);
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
      _gridSelected = const [];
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
    setState(() {
      _selected.clear();
      _gridSelected = const [];
    });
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
    final edited = await showFilenameDatePatternEditor(
      context,
      initial: filenameDatePatternEditorText(label: group.pattern.label, regex: group.pattern.regex),
    );
    if (edited == null || edited.isEmpty) {
      return;
    }
    final compiled = compileFilenameDatePatternInput(edited);
    if (compiled == null || !filenameDatePatternInputIsValid(edited)) {
      if (mounted) {
        ref.read(toastServiceProvider).error(context.t.filename_date_repair_invalid_regex);
      }
      return;
    }

    final service = ref.read(filenameDateRepairServiceProvider);
    final pattern = group.pattern.copyWith(regex: compiled, label: edited, builtin: false);
    final patterns = service.loadPatterns().map((item) => item.id == pattern.id ? pattern : item).toList();
    if (patterns.every((item) => item.id != pattern.id)) {
      patterns.add(pattern);
    }
    await service.saveCustomPatterns(patterns);
    await _rescan();
  }

  Future<void> _openViewer(FilenameDateCandidate candidate) async {
    await openFilenameDateAssetViewer(
      context: context,
      ref: ref,
      assets: _visible.map((item) => item.asset).toList(),
      assetKey: candidate.asset.key,
    );
    await _rescan();
  }

  List<FilenameDateCandidate> _candidatesForSelection(List<FilenameDateCandidate> candidates) {
    if (_viewMode == _PatternViewMode.grid) {
      return candidates.where((candidate) {
        return _gridSelected.any((asset) => filenameDatePreviewKey(asset) == candidate.asset.key);
      }).toList();
    }
    return candidates.where((candidate) => _selected.contains(candidate.asset.key)).toList();
  }

  @override
  Widget build(BuildContext context) {
    final repair = ref.watch(filenameDateRepairProvider);
    final group = ref.read(filenameDateRepairProvider.notifier).groupById(widget.patternId);
    final candidates = group == null
        ? const <FilenameDateCandidate>[]
        : visibleFilenameDateCandidates(group, datesToFixOnly: repair.datesToFixOnly);
    final showGrid = _viewMode == _PatternViewMode.grid;
    final selectedCandidates = _candidatesForSelection(candidates);
    final readonly = ref.watch(readonlyModeProvider);
    final hasSelection = selectedCandidates.isNotEmpty;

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
                    _selected.clear();
                    _gridSelected = const [];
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
                if (hasSelection)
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
                      ? FilenameDatePhotoGrid(
                          assets: [for (final candidate in candidates) candidate.asset],
                          groupDates: {
                            if (_grouping == _DateGrouping.filename)
                              for (final candidate in candidates) candidate.asset.key: candidate.proposedAt,
                          },
                          onSelectionChanged: (selected) => setState(() => _gridSelected = selected),
                        )
                      : _buildList(candidates, group.pattern, readonly),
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

  Widget _buildList(List<FilenameDateCandidate> candidates, FilenameDatePattern pattern, bool readonly) {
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
          trailing: candidate.needsReview
              ? Wrap(
                  spacing: 0,
                  children: [
                    IconButton(
                      tooltip: context.t.filename_date_repair_keep_current,
                      onPressed: _busy ? null : () => unawaited(_keepCurrent([candidate])),
                      icon: const Icon(Icons.check_circle_outline),
                    ),
                    IconButton(
                      tooltip: context.t.filename_date_repair_use_filename,
                      onPressed: readonly || _busy ? null : () => unawaited(_writeCandidates([candidate])),
                      icon: const Icon(Icons.event_available_outlined),
                    ),
                    IconButton(
                      tooltip: context.t.edit_date_and_time,
                      onPressed: readonly || _busy ? null : () => unawaited(_editDateThenWrite([candidate])),
                      icon: const Icon(Icons.edit_calendar_outlined),
                    ),
                  ],
                )
              : null,
          onTap: () {
            if (_selected.isNotEmpty) {
              setState(() {
                if (!_selected.add(candidate.asset.key)) {
                  _selected.remove(candidate.asset.key);
                }
              });
              return;
            }
            unawaited(_openViewer(candidate));
          },
          onLongPress: () => setState(() => _selected.add(candidate.asset.key)),
        );
      },
    );
  }
}
