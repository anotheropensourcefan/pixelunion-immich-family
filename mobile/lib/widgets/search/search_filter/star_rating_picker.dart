import 'package:flutter/material.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:immich_mobile/generated/translations.g.dart';
import 'package:immich_mobile/models/search/search_filter.model.dart';
import 'package:immich_mobile/utils/option.dart';
import 'package:immich_mobile/widgets/search/search_filter/match_mode_toggle.dart';

class StarRatingPicker extends HookWidget {
  const StarRatingPicker({super.key, required this.onSelect, this.filter});
  final Function(SearchRatingFilter) onSelect;
  final SearchRatingFilter? filter;

  @override
  Widget build(BuildContext context) {
    final selectedRating = useState(filter);
    final pickerMode = useState(filter?.mode ?? SearchMatchMode.include);

    return Column(
      children: [
        MatchModeToggle(
          mode: pickerMode.value,
          onChanged: (mode) {
            pickerMode.value = mode;
            final current = selectedRating.value ?? const SearchRatingFilter();
            final next = current.copyWith(mode: mode);
            selectedRating.value = next;
            onSelect(next);
          },
        ),
        RadioGroup(
          groupValue: selectedRating.value?.rating.fold((v) => v ?? 0, () => null),
          onChanged: (int? newValue) {
            if (newValue == null) {
              return;
            }
            final newFilter = SearchRatingFilter(
              rating: Option.some(newValue == 0 ? null : newValue),
              mode: pickerMode.value,
            );
            selectedRating.value = newFilter;
            onSelect(newFilter);
          },
          child: Column(
            children: List.generate(
              6,
              (index) => RadioListTile<int>(
                key: Key("star_$index"),
                title: Text(context.t.rating_count(count: index)),
                value: index,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
