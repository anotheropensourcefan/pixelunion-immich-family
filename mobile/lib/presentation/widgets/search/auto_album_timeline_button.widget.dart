import 'dart:async';

import 'package:auto_route/auto_route.dart';
import 'package:flutter/material.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:immich_mobile/domain/services/timeline.service.dart';
import 'package:immich_mobile/extensions/build_context_extensions.dart';
import 'package:immich_mobile/generated/translations.g.dart';
import 'package:immich_mobile/models/auto_album/auto_album.model.dart';
import 'package:immich_mobile/models/search/search_filter.model.dart';
import 'package:immich_mobile/presentation/pages/search/paginated_search.provider.dart';
import 'package:immich_mobile/providers/infrastructure/album.provider.dart';
import 'package:immich_mobile/providers/infrastructure/auto_album.provider.dart';
import 'package:immich_mobile/providers/infrastructure/readonly_mode.provider.dart';
import 'package:immich_mobile/providers/infrastructure/timeline.provider.dart';
import 'package:immich_mobile/routing/router.dart';
import 'package:immich_mobile/widgets/common/immich_toast.dart';

class AutoAlbumTimelineButton extends ConsumerStatefulWidget {
  const AutoAlbumTimelineButton({super.key});

  @override
  ConsumerState<AutoAlbumTimelineButton> createState() => _AutoAlbumTimelineButtonState();
}

class _AutoAlbumTimelineButtonState extends ConsumerState<AutoAlbumTimelineButton> {
  bool _busy = false;

  Future<void> _onPressed() async {
    if (_busy) {
      return;
    }

    final filter = ref.read(currentSearchFilterProvider);
    if (filter == null || filter.isEmpty) {
      return;
    }

    final editingId = ref.read(autoAlbumEditProvider);
    if (editingId != null) {
      await _saveEditedFilters(editingId, filter);
      return;
    }

    await showModalBottomSheet<void>(
      context: context,
      builder: (context) => _AutoAlbumChoiceSheet(
        onCreate: () {
          Navigator.of(context).pop();
          unawaited(_createAutoAlbum(filter));
        },
        onReplace: () {
          Navigator.of(context).pop();
          unawaited(_replaceExisting(filter));
        },
      ),
    );
  }

  Future<void> _createAutoAlbum(SearchFilter filter) async {
    final result = await showDialog<_CreateAutoAlbumResult>(
      context: context,
      builder: (context) => const _CreateAutoAlbumDialog(),
    );
    if (result == null || result.name.isEmpty || !mounted) {
      return;
    }

    setState(() => _busy = true);
    try {
      await ref.read(paginatedSearchProvider.notifier).loadAllRemaining();
      final album = await ref
          .read(autoAlbumProvider.notifier)
          .create(name: result.name, filter: filter, keepManualAdds: result.keepManualAdds);
      if (!mounted) {
        return;
      }
      ImmichToast.show(
        context: context,
        msg: context.t.auto_album_created(album: album.name),
        toastType: ToastType.success,
      );
      unawaited(context.pushRoute(RemoteAlbumRoute(album: album)));
    } catch (_) {
      if (!mounted) {
        return;
      }
      ImmichToast.show(context: context, msg: context.t.auto_album_create_failed, toastType: ToastType.error);
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _replaceExisting(SearchFilter filter) async {
    final records = ref.read(autoAlbumProvider).values.toList();
    if (records.isEmpty) {
      ImmichToast.show(context: context, msg: context.t.auto_album_no_existing);
      return;
    }

    final albums = ref.read(remoteAlbumLookupProvider);
    final selected = await showModalBottomSheet<AutoAlbumRecord>(
      context: context,
      builder: (context) => _ReplaceAutoAlbumSheet(records: records, albumName: (id) => albums[id] ?? id),
    );
    if (selected == null || !mounted) {
      return;
    }

    setState(() => _busy = true);
    try {
      await ref.read(autoAlbumProvider.notifier).replaceFilters(selected.albumId, filter);
      if (!mounted) {
        return;
      }
      ImmichToast.show(
        context: context,
        msg: context.t.auto_album_filters_updated(album: albums[selected.albumId] ?? selected.albumId),
        toastType: ToastType.success,
      );
    } catch (_) {
      if (!mounted) {
        return;
      }
      ImmichToast.show(context: context, msg: context.t.auto_album_sync_failed, toastType: ToastType.error);
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _saveEditedFilters(String albumId, SearchFilter filter) async {
    setState(() => _busy = true);
    try {
      await ref.read(autoAlbumProvider.notifier).replaceFilters(albumId, filter);
      ref.read(autoAlbumEditProvider.notifier).clear();
      if (!mounted) {
        return;
      }
      final albumName = ref.read(remoteAlbumLookupProvider)[albumId] ?? albumId;
      ImmichToast.show(
        context: context,
        msg: context.t.auto_album_filters_updated(album: albumName),
        toastType: ToastType.success,
      );
    } catch (_) {
      if (!mounted) {
        return;
      }
      ImmichToast.show(context: context, msg: context.t.auto_album_sync_failed, toastType: ToastType.error);
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (ref.watch(readonlyModeProvider)) {
      return const SizedBox.shrink();
    }

    final timeline = ref.watch(timelineServiceProvider);
    if (timeline.origin != TimelineOrigin.search) {
      return const SizedBox.shrink();
    }

    final filter = ref.watch(currentSearchFilterProvider);
    if (filter == null || filter.isEmpty) {
      return const SizedBox.shrink();
    }

    final editing = ref.watch(autoAlbumEditProvider) != null;
    final label = editing ? context.t.auto_album_save_filters : context.t.auto_album;

    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ElevatedButton.icon(
        onPressed: _busy ? null : () => unawaited(_onPressed()),
        icon: _busy
            ? SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(strokeWidth: 2, color: context.colorScheme.onPrimary),
              )
            : Icon(Icons.auto_fix_high, color: context.colorScheme.onPrimary),
        label: Text(label, style: context.textTheme.titleSmall?.copyWith(color: context.colorScheme.onPrimary)),
      ),
    );
  }
}

final remoteAlbumLookupProvider = Provider<Map<String, String>>((ref) {
  final albums = ref.watch(remoteAlbumProvider.select((state) => state.albums));
  return {for (final album in albums) album.id: album.name};
});

class _AutoAlbumChoiceSheet extends StatelessWidget {
  const _AutoAlbumChoiceSheet({required this.onCreate, required this.onReplace});

  final VoidCallback onCreate;
  final VoidCallback onReplace;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(leading: const Icon(Icons.auto_fix_high), title: Text(context.t.auto_album_create), onTap: onCreate),
          ListTile(
            leading: const Icon(Icons.tune),
            title: Text(context.t.auto_album_replace_filters),
            onTap: onReplace,
          ),
        ],
      ),
    );
  }
}

class _CreateAutoAlbumResult {
  final String name;
  final bool keepManualAdds;

  const _CreateAutoAlbumResult({required this.name, required this.keepManualAdds});
}

class _CreateAutoAlbumDialog extends StatefulWidget {
  const _CreateAutoAlbumDialog();

  @override
  State<_CreateAutoAlbumDialog> createState() => _CreateAutoAlbumDialogState();
}

class _CreateAutoAlbumDialogState extends State<_CreateAutoAlbumDialog> {
  final _nameController = TextEditingController();
  bool _keepManualAdds = false;

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(context.t.auto_album_create, style: const TextStyle(fontWeight: FontWeight.bold)),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _nameController,
            textCapitalization: TextCapitalization.words,
            autofocus: true,
            decoration: InputDecoration(hintText: context.t.name, border: const OutlineInputBorder()),
          ),
          const SizedBox(height: 12),
          SwitchListTile.adaptive(
            contentPadding: EdgeInsets.zero,
            value: _keepManualAdds,
            onChanged: (value) => setState(() => _keepManualAdds = value),
            title: Text(context.t.auto_album_keep_manual),
            subtitle: Text(context.t.auto_album_keep_manual_description),
          ),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(context.t.cancel)),
        TextButton(
          onPressed: () {
            Navigator.of(
              context,
            ).pop(_CreateAutoAlbumResult(name: _nameController.text.trim(), keepManualAdds: _keepManualAdds));
          },
          child: Text(context.t.create_album),
        ),
      ],
    );
  }
}

class _ReplaceAutoAlbumSheet extends StatelessWidget {
  const _ReplaceAutoAlbumSheet({required this.records, required this.albumName});

  final List<AutoAlbumRecord> records;
  final String Function(String albumId) albumName;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(context.t.auto_album_replace_filters_title, style: context.textTheme.titleMedium),
            ),
          ),
          for (final record in records)
            ListTile(
              leading: const Icon(Icons.auto_fix_high),
              title: Text(albumName(record.albumId)),
              onTap: () => Navigator.of(context).pop(record),
            ),
        ],
      ),
    );
  }
}
