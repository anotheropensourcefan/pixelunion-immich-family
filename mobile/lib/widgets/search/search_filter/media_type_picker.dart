import 'package:flutter/material.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:immich_mobile/domain/models/asset/base_asset.model.dart';
import 'package:immich_mobile/generated/translations.g.dart';
import 'package:immich_mobile/models/search/search_filter.model.dart';
import 'package:immich_mobile/widgets/search/search_filter/match_mode_toggle.dart';

class MediaTypePicker extends HookWidget {
  const MediaTypePicker({super.key, required this.onSelect, this.filter, this.mode = SearchMatchMode.include});

  final Function(AssetType, SearchMatchMode) onSelect;
  final AssetType? filter;
  final SearchMatchMode mode;

  @override
  Widget build(BuildContext context) {
    final selectedMediaType = useState(filter ?? AssetType.other);
    final pickerMode = useState(mode);

    return Column(
      children: [
        MatchModeToggle(
          mode: pickerMode.value,
          onChanged: (value) {
            pickerMode.value = value;
            onSelect(selectedMediaType.value, value);
          },
        ),
        RadioGroup(
          onChanged: (value) {
            selectedMediaType.value = value!;
            onSelect(value, pickerMode.value);
          },
          groupValue: selectedMediaType.value,
          child: Column(
            children: [
              RadioListTile(key: const Key("all"), title: Text(context.t.all), value: AssetType.other),
              RadioListTile(key: const Key("image"), title: Text(context.t.image), value: AssetType.image),
              RadioListTile(key: const Key("video"), title: Text(context.t.video), value: AssetType.video),
            ],
          ),
        ),
      ],
    );
  }
}
