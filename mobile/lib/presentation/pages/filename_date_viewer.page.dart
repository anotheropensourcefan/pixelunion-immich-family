import 'dart:async';

import 'package:auto_route/auto_route.dart';
import 'package:flutter/material.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:immich_mobile/domain/filename_date/filename_date_description.dart';
import 'package:immich_mobile/domain/filename_date/filename_date_pattern.dart';
import 'package:immich_mobile/domain/filename_date/filename_date_review.dart';
import 'package:immich_mobile/domain/filename_date/filename_date_scanner.dart';
import 'package:immich_mobile/domain/models/asset/base_asset.model.dart';
import 'package:immich_mobile/domain/services/timeline.service.dart';
import 'package:immich_mobile/extensions/build_context_extensions.dart';
import 'package:immich_mobile/generated/translations.g.dart';
import 'package:immich_mobile/presentation/widgets/asset_viewer/asset_viewer.page.dart';
import 'package:immich_mobile/providers/infrastructure/current_album.provider.dart';
import 'package:immich_mobile/presentation/widgets/filename_date/filename_date_widgets.dart';
import 'package:immich_mobile/providers/asset_viewer/asset_viewer.provider.dart';
import 'package:immich_mobile/providers/infrastructure/filename_date_repair.provider.dart';
import 'package:immich_mobile/providers/infrastructure/readonly_mode.provider.dart';
import 'package:immich_mobile/providers/infrastructure/timeline.provider.dart';
import 'package:immich_mobile/providers/infrastructure/toast.provider.dart';
import 'package:immich_mobile/providers/user.provider.dart';
import 'package:immich_mobile/utils/error_handler.dart';
import 'package:immich_mobile/widgets/common/confirm_dialog.dart';
import 'package:immich_mobile/widgets/common/date_time_picker.dart';

@RoutePage()
class FilenameDateViewerPage extends ConsumerStatefulWidget {
  const FilenameDateViewerPage({
    super.key,
    required this.patternId,
    required this.initialIndex,
    required this.unmatched,
    this.assetKey,
  });

  final String patternId;
  final int initialIndex;
  final bool unmatched;
  final String? assetKey;

  @override
  ConsumerState<FilenameDateViewerPage> createState() => _FilenameDateViewerPageState();
}

class _FilenameDateViewerPageState extends ConsumerState<FilenameDateViewerPage> {
  TimelineService? _timeline;
  List<BaseAsset> _preview = [];
  bool _loading = true;
  bool _busy = false;
  bool _keptCurrent = false;
  bool _usedFilename = false;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  @override
  void dispose() {
    _timeline?.dispose();
    super.dispose();
  }

  List<FilenameDateAsset> get _assets {
    final repair = ref.read(filenameDateRepairProvider);
    if (widget.unmatched) {
      return visibleFilenameDateUnmatched(
        repair.scan?.unmatched ?? const [],
        datesToFixOnly: repair.datesToFixOnly,
      ).map((item) => item.asset).toList();
    }
    final group = ref.read(filenameDateRepairProvider.notifier).groupById(widget.patternId);
    if (group == null) {
      return const [];
    }
    return visibleFilenameDateCandidates(group, datesToFixOnly: repair.datesToFixOnly)
        .map((candidate) => candidate.asset)
        .toList();
  }

  Future<void> _load() async {
    final preview = await ref.read(filenameDateRepairServiceProvider).loadPreviewAssets(_assets);
    if (!mounted) {
      return;
    }
    if (preview.isEmpty) {
      setState(() {
        _preview = preview;
        _loading = false;
      });
      return;
    }

    final timeline = ref.read(timelineFactoryProvider).fromAssets(preview, TimelineOrigin.search);
    for (var i = 0; i < 50 && timeline.totalAssets == 0; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    final index = _initialIndex.clamp(0, preview.length - 1);
    await timeline.loadAssets(index, 1);
    if (!mounted) {
      await timeline.dispose();
      return;
    }
    AssetViewer.setAsset(ref, preview[index]);
    setState(() {
      _preview = preview;
      _timeline = timeline;
      _loading = false;
    });
  }

  int get _initialIndex {
    final assetKey = widget.assetKey;
    if (assetKey == null) {
      return widget.initialIndex;
    }
    final assets = _assets;
    final index = assets.indexWhere((asset) => asset.key == assetKey);
    return index < 0 ? widget.initialIndex : index;
  }

  FilenameDateCandidate? _candidateFor(BaseAsset? asset) {
    if (asset == null || widget.unmatched) {
      return null;
    }
    final group = ref.read(filenameDateRepairProvider.notifier).groupById(widget.patternId);
    if (group == null) {
      return null;
    }
    for (final candidate in group.candidates) {
      if (candidate.asset.id == asset.id || candidate.asset.id == asset.remoteId || candidate.asset.id == asset.localId) {
        return candidate;
      }
    }
    return null;
  }

  FilenameDateUnmatchedItem? _unmatchedFor(BaseAsset? asset) {
    if (asset == null || !widget.unmatched) {
      return null;
    }
    for (final item in ref.read(filenameDateRepairProvider).scan?.unmatched ?? const <FilenameDateUnmatchedItem>[]) {
      if (item.asset.id == asset.id || item.asset.id == asset.remoteId || item.asset.id == asset.localId) {
        return item;
      }
    }
    return null;
  }

  Future<void> _rescan() async {
    final user = ref.read(currentUserProvider);
    if (user == null) {
      return;
    }
    await ref.read(filenameDateRepairProvider.notifier).scan(user.id);
  }

  Future<void> _keepCurrent(FilenameDateCandidate candidate) async {
    await ref.read(filenameDateRepairServiceProvider).keepCurrent([candidate.asset]);
    setState(() {
      _keptCurrent = true;
      _usedFilename = false;
    });
    await _rescan();
  }

  Future<void> _useFilename(FilenameDateCandidate candidate, {DateTime? override}) async {
    if (ref.read(readonlyModeProvider)) {
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => ConfirmDialog(
        title: context.t.filename_date_repair_short_title,
        content: context.t.filename_date_repair_confirm_write(count: 1),
        ok: context.t.confirm,
      ),
    );
    if (confirmed != true) {
      return;
    }

    setState(() => _busy = true);
    try {
      await ref.read(filenameDateRepairServiceProvider).applyCandidates([candidate], override: override);
      if (mounted) {
        ref.read(toastServiceProvider).success(context.t.filename_date_repair_applied(count: 1));
      }
      setState(() {
        _usedFilename = true;
        _keptCurrent = false;
      });
      await _rescan();
    } catch (error, stack) {
      handleError(error, stack: stack, description: 'Failed to apply filename date');
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _editThenUse(FilenameDateCandidate candidate) async {
    final picked = await showDateTimePicker(context: context, initialDateTime: candidate.proposedAt);
    if (picked == null) {
      return;
    }
    await _useFilename(candidate, override: DateTime.parse(picked));
  }

  Future<void> _setUnmatchedDate(FilenameDateUnmatchedItem item) async {
    if (ref.read(readonlyModeProvider)) {
      return;
    }
    final picked = await showDateTimePicker(
      context: context,
      initialDateTime: filenameDateDisplayDateTime(item.asset) ?? DateTime.now(),
    );
    if (picked == null || !mounted) {
      return;
    }
    final dateTime = DateTime.parse(picked);
    final service = ref.read(filenameDateRepairServiceProvider);
    var pattern = service.loadDescriptionPattern();
    if (pattern == null) {
      pattern = defaultFilenameDateDescriptionPattern;
      final remember = await showDialog<bool>(
        context: context,
        builder: (_) => ConfirmDialog(
          title: context.t.filename_date_repair_description_pattern_title,
          content: formatFilenameDateDescription(pattern!, dateTime, item.asset.name),
          ok: context.t.confirm,
        ),
      );
      if (remember == true) {
        await service.saveDescriptionPattern(pattern);
      }
    }

    setState(() => _busy = true);
    try {
      await service.applyUnmatchedDate(asset: item.asset, dateTime: dateTime, descriptionPattern: pattern);
      if (mounted) {
        ref.read(toastServiceProvider).success(context.t.filename_date_repair_applied(count: 1));
      }
      await _rescan();
    } catch (error, stack) {
      handleError(error, stack: stack, description: 'Failed to set unmatched date');
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (_timeline == null || _preview.isEmpty) {
      return Scaffold(body: Center(child: Text(context.t.filename_date_repair_photo_unavailable)));
    }

    return ProviderScope(
      overrides: [
        timelineServiceProvider.overrideWithValue(_timeline!),
        currentRemoteAlbumScopedProvider.overrideWithValue(null),
      ],
      child: Column(
        children: [
          Expanded(child: AssetViewer(initialIndex: _initialIndex.clamp(0, _preview.length - 1))),
          _ViewerDateBar(
            busy: _busy,
            keptCurrent: _keptCurrent,
            usedFilename: _usedFilename,
            candidateFor: _candidateFor,
            unmatchedFor: _unmatchedFor,
            onKeepCurrent: _keepCurrent,
            onUseFilename: _useFilename,
            onEditThenUse: _editThenUse,
            onSetUnmatchedDate: _setUnmatchedDate,
          ),
        ],
      ),
    );
  }
}

class _ViewerDateBar extends ConsumerWidget {
  const _ViewerDateBar({
    required this.busy,
    required this.keptCurrent,
    required this.usedFilename,
    required this.candidateFor,
    required this.unmatchedFor,
    required this.onKeepCurrent,
    required this.onUseFilename,
    required this.onEditThenUse,
    required this.onSetUnmatchedDate,
  });

  final bool busy;
  final bool keptCurrent;
  final bool usedFilename;
  final FilenameDateCandidate? Function(BaseAsset? asset) candidateFor;
  final FilenameDateUnmatchedItem? Function(BaseAsset? asset) unmatchedFor;
  final Future<void> Function(FilenameDateCandidate candidate) onKeepCurrent;
  final Future<void> Function(FilenameDateCandidate candidate, {DateTime? override}) onUseFilename;
  final Future<void> Function(FilenameDateCandidate candidate) onEditThenUse;
  final Future<void> Function(FilenameDateUnmatchedItem item) onSetUnmatchedDate;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final current = ref.watch(assetViewerProvider.select((state) => state.currentAsset));
    final candidate = candidateFor(current);
    final unmatched = unmatchedFor(current);
    final readonly = ref.watch(readonlyModeProvider);

    return Material(
      color: context.colorScheme.surface.withValues(alpha: 0.94),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: candidate != null
              ? FilenameDateLines(
                  filename: candidate.asset.name,
                  pattern: candidate.match.pattern,
                  currentAt: filenameDateDisplayDateTime(candidate.asset),
                  proposedAt: candidate.proposedAt,
                  alreadyCorrect: candidate.alreadyMatches,
                  keptCurrent: candidate.keptCurrent || keptCurrent,
                  currentMuted: usedFilename,
                  proposedMuted: keptCurrent || candidate.keptCurrent,
                  currentTrailing: FilenameDateCheckButton(
                    tooltip: context.t.filename_date_repair_keep_current,
                    onPressed: busy ? null : () => unawaited(onKeepCurrent(candidate)),
                  ),
                  proposedTrailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        tooltip: context.t.edit_date_and_time,
                        onPressed: readonly || busy ? null : () => unawaited(onEditThenUse(candidate)),
                        icon: const Icon(Icons.edit_calendar_outlined),
                      ),
                      FilenameDateCheckButton(
                        tooltip: context.t.filename_date_repair_use_filename,
                        onPressed: readonly || busy || !candidate.needsReview
                            ? null
                            : () => unawaited(onUseFilename(candidate)),
                      ),
                    ],
                  ),
                )
              : unmatched != null
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    FilenameDateLines(
                      filename: unmatched.asset.name,
                      currentAt: filenameDateDisplayDateTime(unmatched.asset),
                      alreadyCorrect: unmatched.alreadyCorrect,
                      chosenAt: unmatched.descriptionDate,
                    ),
                    TextButton(
                      onPressed: readonly || busy ? null : () => unawaited(onSetUnmatchedDate(unmatched)),
                      child: Text(context.t.edit_date_and_time),
                    ),
                  ],
                )
              : const SizedBox.shrink(),
        ),
      ),
    );
  }
}
