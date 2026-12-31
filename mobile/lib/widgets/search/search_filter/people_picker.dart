import 'package:flutter/material.dart';
import 'package:flutter_hooks/flutter_hooks.dart' hide Store;
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:immich_mobile/data/store.dart';
import 'package:immich_mobile/extensions/asyncvalue_extensions.dart';
import 'package:immich_mobile/extensions/build_context_extensions.dart';
import 'package:immich_mobile/extensions/string_extensions.dart';
import 'package:immich_mobile/generated/translations.g.dart';
import 'package:immich_mobile/models/search/search_filter.model.dart';
import 'package:immich_mobile/pages/common/large_leading_tile.dart';
import 'package:immich_mobile/presentation/widgets/people/person_circle_avatar.widget.dart';
import 'package:immich_mobile/widgets/common/scaffold_error_body.dart';
import 'package:immich_mobile/widgets/common/search_field.dart';
import 'package:immich_mobile/widgets/search/search_filter/match_mode_toggle.dart';

class PeoplePickerSelection {
  const PeoplePickerSelection({required this.people, required this.onlyThisPerson, required this.noPeople});

  final Set<SearchPersonSelection> people;
  final bool onlyThisPerson;
  final bool noPeople;
}

class PeoplePicker extends HookConsumerWidget {
  const PeoplePicker({
    super.key,
    required this.onSelect,
    this.initialSelection,
    this.initialOnlyThisPerson = false,
    this.initialNoPeople = false,
  });

  final Function(PeoplePickerSelection) onSelect;
  final Set<SearchPersonSelection>? initialSelection;
  final bool initialOnlyThisPerson;
  final bool initialNoPeople;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final formFocus = useFocusNode();
    const imageSize = 60.0;
    final searchQuery = useState('');
    final people = ref.watch(Store.people.all());
    final selectedPeople = useState<Map<String, SearchPersonSelection>>({
      for (final selection in initialSelection ?? const <SearchPersonSelection>{}) selection.person.id: selection,
    });
    final pickerMode = useState(SearchMatchMode.include);
    final onlyThisPerson = useState(initialOnlyThisPerson);
    final noPeople = useState(initialNoPeople);

    void emit() {
      onSelect(
        PeoplePickerSelection(
          people: selectedPeople.value.values.toSet(),
          onlyThisPerson: onlyThisPerson.value,
          noPeople: noPeople.value,
        ),
      );
    }

    final includedCount = selectedPeople.value.values.where((s) => s.mode == SearchMatchMode.include).length;

    return Column(
      children: [
        MatchModeToggle(mode: pickerMode.value, onChanged: (mode) => pickerMode.value = mode),
        SwitchListTile(
          key: const Key('only_this_person'),
          title: Text(context.t.search_filter_only_this_person),
          value: onlyThisPerson.value,
          onChanged: includedCount == 1 && !noPeople.value
              ? (value) {
                  onlyThisPerson.value = value;
                  emit();
                }
              : null,
        ),
        SwitchListTile(
          key: const Key('no_people'),
          title: Text(context.t.search_filter_no_people),
          value: noPeople.value,
          onChanged: (value) {
            noPeople.value = value;
            if (value) {
              onlyThisPerson.value = false;
              selectedPeople.value = {
                for (final entry in selectedPeople.value.entries)
                  if (entry.value.mode == SearchMatchMode.exclude) entry.key: entry.value,
              };
            }
            emit();
          },
        ),
        Padding(
          padding: const EdgeInsets.all(8),
          child: SearchField(
            focusNode: formFocus,
            onChanged: (value) => searchQuery.value = value,
            onTapOutside: (_) => formFocus.unfocus(),
            filled: true,
            hintText: context.t.filter_people,
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(left: 16.0, right: 16.0, bottom: 0),
          child: Divider(color: context.colorScheme.surfaceContainerHighest, thickness: 1),
        ),
        Expanded(
          child: people.widgetWhen(
            onError: (_, _) => const ScaffoldErrorBody(withIcon: false),
            onData: (people) {
              final filtered = people
                  .where(
                    (person) => person.name.toLowerCase().removeDiacritics().contains(
                      searchQuery.value.toLowerCase().removeDiacritics(),
                    ),
                  )
                  .toList();
              return ListView.builder(
                shrinkWrap: true,
                itemCount: filtered.length,
                padding: const EdgeInsets.all(8),
                itemBuilder: (context, index) {
                  final person = filtered[index];
                  final current = selectedPeople.value[person.id];
                  final isSelected = current != null;
                  final isExclude = current?.mode == SearchMatchMode.exclude;
                  final selectedColor = isExclude ? context.colorScheme.error : context.primaryColor;

                  return Padding(
                    key: ValueKey(person.id),
                    padding: const EdgeInsets.only(bottom: 2.0),
                    child: LargeLeadingTile(
                      title: Text(
                        person.name.nullIfEmpty ?? context.t.no_name,
                        style: context.textTheme.bodyLarge?.copyWith(
                          fontSize: 20,
                          fontWeight: FontWeight.w500,
                          color: isSelected ? context.colorScheme.onPrimary : context.colorScheme.onSurface,
                        ),
                      ),
                      leading: SizedBox(
                        height: imageSize,
                        child: Material(
                          shape: const CircleBorder(side: BorderSide.none),
                          elevation: 3,
                          child: PersonCircleAvatar(
                            key: ValueKey(person.id),
                            person: person,
                            maxRadius: imageSize / 2,
                          ),
                        ),
                      ),
                      trailing: isExclude
                          ? Icon(Icons.remove_circle_outline, color: context.colorScheme.onPrimary)
                          : null,
                      onTap: () {
                        if (noPeople.value && pickerMode.value == SearchMatchMode.include) {
                          return;
                        }
                        final next = nextSearchMatchMode(current: current?.mode, pickerMode: pickerMode.value);
                        final updated = {...selectedPeople.value};
                        if (next == null) {
                          updated.remove(person.id);
                        } else {
                          updated[person.id] = SearchPersonSelection(person: person, mode: next);
                        }
                        selectedPeople.value = updated;
                        if (updated.values.where((s) => s.mode == SearchMatchMode.include).length != 1) {
                          onlyThisPerson.value = false;
                        }
                        emit();
                      },
                      selected: isSelected,
                      selectedTileColor: selectedColor,
                      tileColor: context.primaryColor.withAlpha(25),
                    ),
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }
}
