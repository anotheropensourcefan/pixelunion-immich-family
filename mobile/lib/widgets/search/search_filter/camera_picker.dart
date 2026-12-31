import 'package:flutter/material.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:immich_mobile/extensions/build_context_extensions.dart';
import 'package:immich_mobile/generated/translations.g.dart';
import 'package:immich_mobile/models/search/search_filter.model.dart';
import 'package:immich_mobile/providers/search/search_filter.provider.dart';
import 'package:immich_mobile/widgets/search/search_filter/common/dropdown.dart';
import 'package:immich_mobile/widgets/search/search_filter/match_mode_toggle.dart';
import 'package:openapi/api.dart';

class CameraPicker extends HookConsumerWidget {
  const CameraPicker({super.key, required this.onSelect, this.filter});

  final Function(SearchCameraFilter) onSelect;
  final SearchCameraFilter? filter;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final makeTextController = useTextEditingController(text: filter?.make);
    final modelTextController = useTextEditingController(text: filter?.model);
    final selectedMake = useState<String?>(filter?.make);
    final selectedModel = useState<String?>(filter?.model);
    final pickerMode = useState(filter?.mode ?? SearchMatchMode.include);

    void emit() {
      onSelect(SearchCameraFilter(make: selectedMake.value, model: selectedModel.value, mode: pickerMode.value));
    }

    final make = ref.watch(
      getSearchSuggestionsProvider(const SearchSuggestionArgs(type: SearchSuggestionType.cameraMake)),
    );

    final models = ref.watch(
      getSearchSuggestionsProvider(
        SearchSuggestionArgs(type: SearchSuggestionType.cameraModel, make: selectedMake.value),
      ),
    );

    final makeWidget = SearchDropdown(
      dropdownMenuEntries: switch (make) {
        AsyncError() => [],
        AsyncData(:final value) => value.map((e) => DropdownMenuEntry(value: e, label: e)).toList(),
        _ => [],
      },
      label: Text(context.t.make),
      controller: makeTextController,
      leadingIcon: const Icon(Icons.photo_camera_rounded),
      onSelected: (value) {
        if (value.toString() == selectedMake.value) {
          return;
        }
        selectedMake.value = value.toString();
        selectedModel.value = null;
        modelTextController.value = TextEditingValue.empty;
        emit();
      },
    );

    final modelWidget = SearchDropdown(
      dropdownMenuEntries: switch (models) {
        AsyncError() => [],
        AsyncData(:final value) => value.map((e) => DropdownMenuEntry(value: e, label: e)).toList(),
        _ => [],
      },
      label: Text(context.t.model),
      controller: modelTextController,
      leadingIcon: const Icon(Icons.camera),
      onSelected: (value) {
        selectedModel.value = value.toString();
        emit();
      },
    );

    return Column(
      children: [
        MatchModeToggle(
          mode: pickerMode.value,
          onChanged: (mode) {
            pickerMode.value = mode;
            emit();
          },
        ),
        const SizedBox(height: 8),
        if (context.isMobile) ...[
          makeWidget,
          const SizedBox(height: 8),
          modelWidget,
        ] else
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              Expanded(child: makeWidget),
              const SizedBox(width: 16),
              Expanded(child: modelWidget),
            ],
          ),
      ],
    );
  }
}
