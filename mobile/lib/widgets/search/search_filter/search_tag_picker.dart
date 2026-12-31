import 'package:flutter/material.dart';
import 'package:flutter_hooks/flutter_hooks.dart' hide Store;
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:immich_mobile/data/store.dart';
import 'package:immich_mobile/extensions/asyncvalue_extensions.dart';
import 'package:immich_mobile/extensions/build_context_extensions.dart';
import 'package:immich_mobile/generated/translations.g.dart';
import 'package:immich_mobile/models/search/search_filter.model.dart';
import 'package:immich_mobile/widgets/common/search_field.dart';
import 'package:immich_mobile/widgets/search/search_filter/match_mode_toggle.dart';

String _trimSlashes(String s) => s.replaceAll(RegExp(r'^/+|/+$'), '');

class SearchTagPicker extends HookConsumerWidget {
  const SearchTagPicker({super.key, required this.onSelect, this.initialSelection});

  final Function(Set<SearchTagSelection>) onSelect;
  final Set<SearchTagSelection>? initialSelection;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final formFocus = useFocusNode();
    final searchQuery = useState('');
    final tags = ref.watch(Store.tags.all());
    final selected = useState<Map<String, SearchTagSelection>>({
      for (final selection in initialSelection ?? const <SearchTagSelection>{}) selection.tag.id: selection,
    });
    final pickerMode = useState(SearchMatchMode.include);
    const borderRadius = BorderRadius.all(Radius.circular(20));

    return Column(
      children: [
        MatchModeToggle(mode: pickerMode.value, onChanged: (mode) => pickerMode.value = mode),
        Padding(
          padding: const EdgeInsets.all(8),
          child: SearchField(
            focusNode: formFocus,
            onChanged: (value) => searchQuery.value = value,
            onTapOutside: (_) => formFocus.unfocus(),
            filled: true,
            hintText: context.t.filter_tags,
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(left: 16.0, right: 16.0, top: 8.0),
          child: Divider(height: 1, color: context.colorScheme.surfaceContainerHighest, thickness: 1),
        ),
        Expanded(
          child: tags.widgetWhen(
            onData: (tags) {
              final trimmedQuery = _trimSlashes(searchQuery.value);
              final queryResult = tags
                  .where((t) => t.value.toLowerCase().contains(trimmedQuery.toLowerCase()))
                  .toList();
              return Material(
                type: MaterialType.transparency,
                clipBehavior: Clip.hardEdge,
                child: ListView.builder(
                  itemCount: queryResult.length,
                  padding: const EdgeInsets.all(8),
                  itemBuilder: (context, index) {
                    final tag = queryResult[index];
                    final current = selected.value[tag.id];
                    final isSelected = current != null;
                    final isExclude = current?.mode == SearchMatchMode.exclude;

                    return Padding(
                      padding: const EdgeInsets.only(bottom: 7.0, right: 2.0, left: 2.0),
                      child: ListTile(
                        shape: const RoundedRectangleBorder(borderRadius: borderRadius),
                        selected: isSelected,
                        selectedTileColor: isExclude ? context.colorScheme.error : context.primaryColor,
                        tileColor: context.primaryColor.withAlpha(25),
                        title: Text(
                          tag.value,
                          style: context.textTheme.bodyLarge?.copyWith(
                            color: isSelected ? context.colorScheme.onPrimary : context.colorScheme.onSurface,
                          ),
                        ),
                        onTap: () {
                          final next = nextSearchMatchMode(current: current?.mode, pickerMode: pickerMode.value);
                          final updated = {...selected.value};
                          if (next == null) {
                            updated.remove(tag.id);
                          } else {
                            updated[tag.id] = SearchTagSelection(tag: tag, mode: next);
                          }
                          selected.value = updated;
                          onSelect(updated.values.toSet());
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
