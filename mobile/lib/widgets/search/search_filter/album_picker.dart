import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:immich_mobile/domain/models/album/album.model.dart';
import 'package:immich_mobile/extensions/build_context_extensions.dart';
import 'package:immich_mobile/extensions/string_extensions.dart';
import 'package:immich_mobile/generated/translations.g.dart';
import 'package:immich_mobile/models/search/search_filter.model.dart';
import 'package:immich_mobile/providers/infrastructure/album.provider.dart';
import 'package:immich_mobile/widgets/common/search_field.dart';
import 'package:immich_mobile/widgets/search/search_filter/match_mode_toggle.dart';

class AlbumPicker extends HookConsumerWidget {
  final Function(Set<SearchAlbumSelection>) onSelect;
  final Set<SearchAlbumSelection>? initialSelection;
  final SearchDisplayMode initialInAlbum;
  final ValueChanged<SearchDisplayMode>? onInAlbumChanged;

  const AlbumPicker({
    super.key,
    required this.onSelect,
    this.initialSelection,
    this.initialInAlbum = SearchDisplayMode.off,
    this.onInAlbumChanged,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final formFocus = useFocusNode();
    final searchQuery = useState('');
    final isLoading = useState(true);
    final albums = ref.watch(remoteAlbumProvider.select((state) => state.albums));
    final companionIndex = ref.watch(companionAlbumIndexProvider);
    final selected = useState<Map<String, SearchAlbumSelection>>({
      for (final selection in initialSelection ?? const <SearchAlbumSelection>{}) selection.album.id: selection,
    });
    final pickerMode = useState(SearchMatchMode.include);
    final inAlbum = useState(initialInAlbum);
    const borderRadius = BorderRadius.all(Radius.circular(20));

    void toggleInAlbum() {
      final target = pickerMode.value == SearchMatchMode.include
          ? SearchDisplayMode.include
          : SearchDisplayMode.exclude;
      inAlbum.value = inAlbum.value == target ? SearchDisplayMode.off : target;
      onInAlbumChanged?.call(inAlbum.value);
    }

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

    Set<SearchAlbumSelection> selectedAlbums(List<RemoteAlbum> source) {
      final byId = {for (final album in source) album.id: album};
      for (final selection in initialSelection ?? const <SearchAlbumSelection>{}) {
        byId.putIfAbsent(selection.album.id, () => selection.album);
      }
      return {
        for (final entry in selected.value.entries)
          if (byId[entry.key] != null) SearchAlbumSelection(album: byId[entry.key]!, mode: entry.value.mode),
      };
    }

    return Column(
      children: [
        MatchModeToggle(
          mode: pickerMode.value,
          onChanged: (mode) {
            pickerMode.value = mode;
            if (inAlbum.value != SearchDisplayMode.off) {
              inAlbum.value = mode == SearchMatchMode.include
                  ? SearchDisplayMode.include
                  : SearchDisplayMode.exclude;
              onInAlbumChanged?.call(inAlbum.value);
            }
          },
        ),
        CheckboxListTile(
          key: const Key('album_in_album'),
          title: Text(context.t.search_filter_in_album),
          subtitle: inAlbum.value == SearchDisplayMode.exclude ? Text(context.t.search_filter_exclude) : null,
          value: inAlbum.value != SearchDisplayMode.off,
          onChanged: (_) => toggleInAlbum(),
        ),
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
                    final matching = albums.where((album) {
                      final familyName = companionIndex.displayName(album).toLowerCase().removeDiacritics();
                      return album.name.toLowerCase().removeDiacritics().contains(query) || familyName.contains(query);
                    }).toList();
                    final filtered =
                        companionIndex.hideCompanions(
                          companionIndex.expandSearchMatches(albums: albums, filtered: matching, query: query),
                        )..sort(
                          (a, b) => companionIndex
                              .displayName(a)
                              .toLowerCase()
                              .compareTo(companionIndex.displayName(b).toLowerCase()),
                        );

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
                          final current = selected.value[album.id];
                          final isSelected = current != null;
                          final isExclude = current?.mode == SearchMatchMode.exclude;

                          return Padding(
                            padding: const EdgeInsets.only(bottom: 7.0, right: 2.0, left: 2.0),
                            child: ListTile(
                              key: ValueKey(album.id),
                              shape: const RoundedRectangleBorder(borderRadius: borderRadius),
                              selected: isSelected,
                              selectedTileColor: isExclude ? context.colorScheme.error : context.primaryColor,
                              tileColor: context.primaryColor.withAlpha(25),
                              leading: Icon(
                                isExclude ? Icons.remove_circle_outline : Icons.photo_album_outlined,
                                color: isSelected ? context.colorScheme.onPrimary : context.colorScheme.onSurface,
                              ),
                              title: Text(
                                companionIndex.displayName(album),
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
                                final next = nextSearchMatchMode(current: current?.mode, pickerMode: pickerMode.value);
                                final updated = {...selected.value};
                                if (next == null) {
                                  updated.remove(album.id);
                                } else {
                                  updated[album.id] = SearchAlbumSelection(album: album, mode: next);
                                }
                                selected.value = updated;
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
