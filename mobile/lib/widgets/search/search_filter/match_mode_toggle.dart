import 'package:flutter/material.dart';
import 'package:immich_mobile/generated/translations.g.dart';
import 'package:immich_mobile/models/search/search_filter.model.dart';

class MatchModeToggle extends StatelessWidget {
  const MatchModeToggle({super.key, required this.mode, required this.onChanged});

  final SearchMatchMode mode;
  final ValueChanged<SearchMatchMode> onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: SegmentedButton<SearchMatchMode>(
        segments: [
          ButtonSegment(value: SearchMatchMode.include, label: Text(context.t.search_filter_include)),
          ButtonSegment(value: SearchMatchMode.exclude, label: Text(context.t.search_filter_exclude)),
        ],
        selected: {mode},
        onSelectionChanged: (selection) => onChanged(selection.first),
      ),
    );
  }
}

String searchFilterChipLabel(String name, SearchMatchMode mode, BuildContext context) {
  return mode == SearchMatchMode.exclude ? context.t.search_filter_excluded(name: name) : name;
}
