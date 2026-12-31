import 'dart:async';

import 'package:flutter/material.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:immich_mobile/domain/filename_date/filename_date_pattern.dart';
import 'package:immich_mobile/domain/filename_date/filename_date_review.dart';
import 'package:immich_mobile/domain/models/asset/base_asset.model.dart';
import 'package:immich_mobile/generated/translations.g.dart';
import 'package:immich_mobile/presentation/widgets/images/thumbnail.widget.dart';
import 'package:immich_mobile/providers/infrastructure/filename_date_repair.provider.dart';

enum _PatternViewMode { list, grid }

class FilenameDatePatternGridPage extends ConsumerStatefulWidget {
  const FilenameDatePatternGridPage({super.key, required this.group});

  final FilenameDatePatternGroup group;

  @override
  ConsumerState<FilenameDatePatternGridPage> createState() => _FilenameDatePatternGridPageState();
}

class _FilenameDatePatternGridPageState extends ConsumerState<FilenameDatePatternGridPage> {
  _PatternViewMode _viewMode = _PatternViewMode.list;
  late final List<FilenameDateMatchLine> _lines;
  final Map<String, BaseAsset> _previewByKey = {};
  bool _loadingGrid = false;

  @override
  void initState() {
    super.initState();
    _lines = filenameDateMatchLines(widget.group);
  }

  Future<void> _ensureGridPreviews() async {
    if (_previewByKey.length >= widget.group.candidates.length || _loadingGrid) {
      return;
    }

    setState(() => _loadingGrid = true);
    try {
      final missing = [
        for (final candidate in widget.group.candidates)
          if (!_previewByKey.containsKey(_filenameAssetKey(candidate.asset))) candidate.asset,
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
          _previewByKey[_assetKey(asset)] = asset;
        }
      });
    } finally {
      if (mounted) {
        setState(() => _loadingGrid = false);
      }
    }
  }

  Future<BaseAsset?> _previewFor(FilenameDateCandidate candidate) async {
    final key = _filenameAssetKey(candidate.asset);
    final cached = _previewByKey[key];
    if (cached != null) {
      return cached;
    }

    final preview = await ref.read(filenameDateRepairServiceProvider).loadPreviewAssets([candidate.asset]);
    if (preview.isEmpty) {
      return null;
    }

    if (mounted) {
      setState(() => _previewByKey[key] = preview.first);
    }
    return preview.first;
  }

  Future<void> _openPhoto(int index) async {
    final candidate = widget.group.candidates[index];
    final preview = await _previewFor(candidate);
    if (!mounted) {
      return;
    }

    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => _FilenameDatePhotoPage(candidate: candidate, preview: preview),
      ),
    );
  }

  void _toggleViewMode() {
    final next = _viewMode == _PatternViewMode.list ? _PatternViewMode.grid : _PatternViewMode.list;
    setState(() => _viewMode = next);
    if (next == _PatternViewMode.grid) {
      unawaited(_ensureGridPreviews());
    }
  }

  @override
  Widget build(BuildContext context) {
    final candidates = widget.group.candidates;
    final showGrid = _viewMode == _PatternViewMode.grid;

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.group.pattern.label),
        actions: [
          IconButton(
            tooltip: showGrid ? context.t.filename_date_repair_view_list : context.t.filename_date_repair_view_grid,
            onPressed: candidates.isEmpty ? null : _toggleViewMode,
            icon: Icon(showGrid ? Icons.view_list_outlined : Icons.grid_view_outlined),
          ),
        ],
      ),
      body: candidates.isEmpty
          ? Center(child: Text(context.t.filename_date_repair_grid_empty))
          : showGrid
          ? _buildGrid(candidates)
          : _buildList(),
    );
  }

  Widget _buildList() {
    return ListView.builder(
      padding: const EdgeInsets.symmetric(vertical: 8),
      itemCount: _lines.length,
      itemBuilder: (context, index) {
        final line = _lines[index];
        return ListTile(
          title: Text(context.t.filename_date_repair_match_line(filename: line.filename, date: line.proposedDate)),
          subtitle: line.skipped ? Text(context.t.filename_date_repair_already_correct) : null,
          trailing: const Icon(Icons.chevron_right),
          onTap: () => unawaited(_openPhoto(index)),
        );
      },
    );
  }

  Widget _buildGrid(List<FilenameDateCandidate> candidates) {
    if (_loadingGrid && _previewByKey.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }

    return GridView.builder(
      padding: const EdgeInsets.all(8),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        crossAxisSpacing: 8,
        mainAxisSpacing: 8,
        childAspectRatio: 0.72,
      ),
      itemCount: candidates.length,
      itemBuilder: (context, index) {
        final candidate = candidates[index];
        final preview = _previewByKey[_filenameAssetKey(candidate.asset)];
        final skipped = candidate.alreadyMatches;
        return InkWell(
          onTap: () => unawaited(_openPhoto(index)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: preview == null ? const ColoredBox(color: Colors.black12) : Thumbnail.fromAsset(asset: preview),
              ),
              const SizedBox(height: 4),
              Text(
                candidate.asset.name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodySmall,
              ),
              Text(
                skipped
                    ? context.t.filename_date_repair_already_correct
                    : formatFilenameDateProposal(candidate.proposedAt),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.labelSmall,
              ),
            ],
          ),
        );
      },
    );
  }
}

class _FilenameDatePhotoPage extends StatelessWidget {
  const _FilenameDatePhotoPage({required this.candidate, required this.preview});

  final FilenameDateCandidate candidate;
  final BaseAsset? preview;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(candidate.asset.name)),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: preview == null
                ? Center(child: Text(context.t.filename_date_repair_photo_unavailable))
                : Thumbnail.fromAsset(
                    asset: preview,
                    fit: BoxFit.contain,
                    size: const Size.square(1280),
                    remoteSize: const Size.square(1280),
                  ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Text(
              candidate.alreadyMatches
                  ? context.t.filename_date_repair_already_correct
                  : context.t.filename_date_repair_match_line(
                      filename: candidate.asset.name,
                      date: formatFilenameDateProposal(candidate.proposedAt),
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

String _assetKey(BaseAsset asset) {
  return switch (asset) {
    RemoteAsset(:final id) => 'remote:$id',
    LocalAsset(:final id) => 'local:$id',
  };
}

String _filenameAssetKey(FilenameDateAsset asset) {
  return asset.isRemote ? 'remote:${asset.id}' : 'local:${asset.id}';
}
