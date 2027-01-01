import 'package:flutter/material.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:immich_mobile/extensions/build_context_extensions.dart';
import 'package:immich_mobile/generated/translations.g.dart';
import 'package:immich_mobile/models/search/search_filter.model.dart';
import 'package:immich_mobile/utils/option.dart';
import 'package:immich_mobile/widgets/search/search_filter/match_mode_toggle.dart';

class StarRatingPicker extends HookWidget {
  const StarRatingPicker({super.key, required this.onSelect, this.filter, this.showRating = true});
  final Function(SearchRatingFilter) onSelect;
  final SearchRatingFilter? filter;
  final bool showRating;

  @override
  Widget build(BuildContext context) {
    final selectedRating = useState(filter?.rating ?? const Option<int?>.none());
    final compares = useState<Set<SearchRatingCompare>>(
      filter?.effectiveCompares ?? const <SearchRatingCompare>{},
    );
    final favorite = useState(filter?.favorite ?? SearchDisplayMode.off);
    final favoriteMode = useState(
      filter?.favorite == SearchDisplayMode.exclude ? SearchMatchMode.exclude : SearchMatchMode.include,
    );

    void emit() {
      onSelect(
        SearchRatingFilter(
          rating: selectedRating.value,
          compares: compares.value,
          favorite: favorite.value,
          mode: compares.value.contains(SearchRatingCompare.equal) || compares.value.isEmpty
              ? SearchMatchMode.include
              : SearchMatchMode.exclude,
        ),
      );
    }

    void selectStars(int? stars) {
      selectedRating.value = Option.some(stars);
      if (compares.value.isEmpty) {
        compares.value = {SearchRatingCompare.equal};
      }
      emit();
    }

    void toggleCompare(SearchRatingCompare compare) {
      final next = {...compares.value};
      if (!next.add(compare)) {
        next.remove(compare);
      }
      compares.value = next;
      emit();
    }

    void toggleFavorite() {
      final target = favoriteMode.value == SearchMatchMode.include
          ? SearchDisplayMode.include
          : SearchDisplayMode.exclude;
      favorite.value = favorite.value == target ? SearchDisplayMode.off : target;
      emit();
    }

    Widget starButton(int stars) {
      final selected = selectedRating.value.isSome && selectedRating.value.unwrapOrNull == stars;
      return IconButton(
        key: Key('star_$stars'),
        tooltip: context.t.rating_count(count: stars),
        onPressed: () => selectStars(stars),
        icon: Icon(
          selected ? Icons.star_rounded : Icons.star_outline_rounded,
          color: selected ? context.colorScheme.primary : context.colorScheme.onSurfaceVariant,
        ),
      );
    }

    Widget compareChip(SearchRatingCompare compare, String label, Key key) {
      final selected = compares.value.contains(compare);
      return FilterChip(
        key: key,
        label: Text(label),
        selected: selected,
        onSelected: (_) => toggleCompare(compare),
      );
    }

    return Column(
      children: [
        if (showRating) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
            child: Wrap(
              alignment: WrapAlignment.center,
              children: [
                TextButton(
                  key: const Key('star_0'),
                  onPressed: () => selectStars(null),
                  child: Text(
                    context.t.rating_count(count: 0),
                    style: TextStyle(
                      color: selectedRating.value.isSome && selectedRating.value.unwrapOrNull == null
                          ? context.colorScheme.primary
                          : null,
                    ),
                  ),
                ),
                for (var stars = 1; stars <= 5; stars++) starButton(stars),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: Wrap(
              spacing: 8,
              children: [
                compareChip(SearchRatingCompare.less, '−', const Key('rating_compare_less')),
                compareChip(SearchRatingCompare.equal, '=', const Key('rating_compare_equal')),
                compareChip(SearchRatingCompare.greater, '+', const Key('rating_compare_greater')),
              ],
            ),
          ),
        ],
        MatchModeToggle(
          mode: favoriteMode.value,
          onChanged: (mode) {
            favoriteMode.value = mode;
            if (favorite.value != SearchDisplayMode.off) {
              favorite.value = mode == SearchMatchMode.include
                  ? SearchDisplayMode.include
                  : SearchDisplayMode.exclude;
              emit();
            }
          },
        ),
        CheckboxListTile(
          key: const Key('star_rating_favorite'),
          title: Text(context.t.favorite),
          subtitle: favorite.value == SearchDisplayMode.exclude ? Text(context.t.search_filter_exclude) : null,
          value: favorite.value != SearchDisplayMode.off,
          onChanged: (_) => toggleFavorite(),
        ),
      ],
    );
  }
}
