import 'package:flutter/material.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:immich_mobile/generated/translations.g.dart';
import 'package:immich_mobile/models/search/search_filter.model.dart';
import 'package:immich_mobile/widgets/search/search_filter/match_mode_toggle.dart';

enum DisplayOption { notInAlbum, favorite, archive }

class DisplayOptionPicker extends HookWidget {
  const DisplayOptionPicker({super.key, required this.onSelect, this.filter});

  final Function(Map<DisplayOption, SearchDisplayMode>) onSelect;
  final SearchDisplayFilters? filter;

  @override
  Widget build(BuildContext context) {
    final options = useState<Map<DisplayOption, SearchDisplayMode>>({
      DisplayOption.notInAlbum: filter?.notInAlbum ?? SearchDisplayMode.off,
      DisplayOption.favorite: filter?.favorite ?? SearchDisplayMode.off,
      DisplayOption.archive: filter?.archive ?? SearchDisplayMode.off,
    });
    final pickerMode = useState(SearchMatchMode.include);

    void toggle(DisplayOption option) {
      final current = options.value[option] ?? SearchDisplayMode.off;
      final target = pickerMode.value == SearchMatchMode.include
          ? SearchDisplayMode.include
          : SearchDisplayMode.exclude;
      final next = current == SearchDisplayMode.off
          ? target
          : current == target
          ? SearchDisplayMode.off
          : target;
      options.value = {...options.value, option: next};
      onSelect(options.value);
    }

    Widget tile(DisplayOption option, String title) {
      final mode = options.value[option] ?? SearchDisplayMode.off;
      return CheckboxListTile(
        title: Text(title),
        subtitle: mode == SearchDisplayMode.exclude ? Text(context.t.search_filter_exclude) : null,
        value: mode != SearchDisplayMode.off,
        onChanged: (_) => toggle(option),
      );
    }

    return ListView(
      shrinkWrap: true,
      children: [
        MatchModeToggle(mode: pickerMode.value, onChanged: (mode) => pickerMode.value = mode),
        tile(DisplayOption.notInAlbum, context.t.search_filter_display_option_not_in_album),
        tile(DisplayOption.favorite, context.t.favorite),
        tile(DisplayOption.archive, context.t.archive),
      ],
    );
  }
}
