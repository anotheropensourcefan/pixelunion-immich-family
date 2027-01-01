import 'package:flutter/material.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:immich_mobile/generated/translations.g.dart';
import 'package:immich_mobile/providers/infrastructure/album.provider.dart';

Future<List<String>?> pickAlbumSyncFolders(
  BuildContext context, {
  required List<String> selected,
}) {
  return showModalBottomSheet<List<String>>(
    context: context,
    isScrollControlled: true,
    builder: (context) => AlbumSyncFolderPicker(selected: selected),
  );
}

class AlbumSyncFolderPicker extends ConsumerStatefulWidget {
  const AlbumSyncFolderPicker({super.key, required this.selected});

  final List<String> selected;

  @override
  ConsumerState<AlbumSyncFolderPicker> createState() => _AlbumSyncFolderPickerState();
}

class _AlbumSyncFolderPickerState extends ConsumerState<AlbumSyncFolderPicker> {
  late final Set<String> _selected = {...widget.selected};

  @override
  Widget build(BuildContext context) {
    final albumsAsync = ref.watch(localAlbumProvider);

    return SafeArea(
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.7,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(context.t.album_sync_pick_folders, style: Theme.of(context).textTheme.titleMedium),
              ),
            ),
            Expanded(
              child: albumsAsync.when(
                data: (albums) {
                  if (albums.isEmpty) {
                    return Center(child: Text(context.t.album_sync_no_folders));
                  }
                  return ListView.builder(
                    itemCount: albums.length,
                    itemBuilder: (context, index) {
                      final album = albums[index];
                      return CheckboxListTile(
                        value: _selected.contains(album.name),
                        title: Text(album.name),
                        subtitle: Text(context.t.items_count(count: album.assetCount)),
                        onChanged: (checked) {
                          setState(() {
                            if (checked ?? false) {
                              _selected.add(album.name);
                            } else {
                              _selected.remove(album.name);
                            }
                          });
                        },
                      );
                    },
                  );
                },
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (_, _) => Center(child: Text(context.t.album_sync_no_folders)),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(context.t.cancel)),
                  const Spacer(),
                  FilledButton(
                    onPressed: () => Navigator.of(context).pop(_selected.toList()),
                    child: Text(context.t.save),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
