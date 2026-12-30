import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:immich_mobile/domain/models/album/album.model.dart';
import 'package:immich_mobile/extensions/build_context_extensions.dart';
import 'package:immich_mobile/extensions/string_extensions.dart';
import 'package:immich_mobile/generated/translations.g.dart';
import 'package:immich_mobile/providers/infrastructure/album.provider.dart';
import 'package:immich_mobile/widgets/common/search_field.dart';

class AlbumPicker extends HookConsumerWidget {
  const AlbumPicker({super.key, required this.onSelect, this.initialSelection});

  final Function(Set<RemoteAlbum>) onSelect;
  final Set<RemoteAlbum>? initialSelection;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final formFocus = useFocusNode();
    final searchQuery = useState('');
    final isLoading = useState(true);
    final albums = ref.watch(remoteAlbumProvider.select((state) => state.albums));
    final selectedIds = useState<Set<String>>({...?initialSelection?.map((album) => album.id)});
    const borderRadius = BorderRadius.all(Radius.circular(20));

    useEffect(() {
      unawaited(() async {
        try {
          await ref.read(remoteAlbumProvider.notifier).refresh();
        } catch (_) {
          // Keep any albums already loaded in the provider.
        } finally {
          if (context.mounted) {
            isLoading.value = false;
          }
        }
      }());
      return null;
    }, const []);

    Set<RemoteAlbum> selectedAlbums(List<RemoteAlbum> source) {
      final byId = {for (final album in source) album.id: album};
      for (final album in initialSelection ?? const <RemoteAlbum>{}) {
        byId.putIfAbsent(album.id, () => album);
      }
      return {
        for (final id in selectedIds.value)
          if (byId[id] != null) byId[id]!,
      };
    }

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(8),
          child: SearchField(
            focusNode: formFocus,
            onChanged: (value) => searchQuery.value = value,
            onTapOutside: (_) => formFocus.unfocus(),
            filled: true,
            hintText: context.t.filter_albums,
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(left: 16.0, right: 16.0, top: 8.0),
          child: Divider(height: 1, color: context.colorScheme.surfaceContainerHighest, thickness: 1),
        ),
        Expanded(
          child: isLoading.value && albums.isEmpty
              ? const Center(child: CircularProgressIndicator())
              : Builder(
                  builder: (context) {
                    final query = searchQuery.value.toLowerCase().removeDiacritics();
                    final filtered =
                        albums.where((album) => album.name.toLowerCase().removeDiacritics().contains(query)).toList()
                          ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));

                    if (filtered.isEmpty) {
                      return Center(
                        child: Text(
                          context.t.no_albums_found,
                          style: context.textTheme.bodyLarge?.copyWith(color: context.colorScheme.onSurfaceVariant),
                        ),
                      );
                    }

                    return Material(
                      type: MaterialType.transparency,
                      clipBehavior: Clip.hardEdge,
                      child: ListView.builder(
                        itemCount: filtered.length,
                        padding: const EdgeInsets.all(8),
                        itemBuilder: (context, index) {
                          final album = filtered[index];
                          final isSelected = selectedIds.value.contains(album.id);

                          return Padding(
                            padding: const EdgeInsets.only(bottom: 7.0, right: 2.0, left: 2.0),
                            child: ListTile(
                              key: ValueKey(album.id),
                              shape: const RoundedRectangleBorder(borderRadius: borderRadius),
                              selected: isSelected,
                              selectedTileColor: context.primaryColor,
                              tileColor: context.primaryColor.withAlpha(25),
                              leading: Icon(
                                Icons.photo_album_outlined,
                                color: isSelected ? context.colorScheme.onPrimary : context.colorScheme.onSurface,
                              ),
                              title: Text(
                                album.name,
                                style: context.textTheme.bodyLarge?.copyWith(
                                  color: isSelected ? context.colorScheme.onPrimary : context.colorScheme.onSurface,
                                ),
                              ),
                              subtitle: Text(
                                context.t.items_count(count: album.assetCount),
                                style: context.textTheme.bodyMedium?.copyWith(
                                  color: isSelected
                                      ? context.colorScheme.onPrimary
                                      : context.colorScheme.onSurfaceVariant,
                                ),
                              ),
                              onTap: () {
                                final newSelected = {...selectedIds.value};
                                if (isSelected) {
                                  newSelected.remove(album.id);
                                } else {
                                  newSelected.add(album.id);
                                }
                                selectedIds.value = newSelected;
                                onSelect(selectedAlbums(albums));
                              },
                            ),
                          );
                        },
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}
