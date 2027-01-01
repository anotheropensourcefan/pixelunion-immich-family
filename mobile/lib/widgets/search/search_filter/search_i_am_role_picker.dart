import 'package:flutter/material.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:immich_mobile/domain/models/album/album.model.dart';
import 'package:immich_mobile/extensions/build_context_extensions.dart';
import 'package:immich_mobile/generated/translations.g.dart';
import 'package:immich_mobile/models/search/search_filter.model.dart';
import 'package:immich_mobile/widgets/search/search_filter/match_mode_toggle.dart';

class SearchIAmRolePicker extends HookWidget {
  const SearchIAmRolePicker({
    super.key,
    required this.onSelect,
    this.initialRole,
    this.initialMode = SearchMatchMode.include,
    this.onModeChanged,
  });

  final ValueChanged<AlbumUserRole?> onSelect;
  final AlbumUserRole? initialRole;
  final SearchMatchMode initialMode;
  final ValueChanged<SearchMatchMode>? onModeChanged;

  @override
  Widget build(BuildContext context) {
    final selected = useState(initialRole);
    final pickerMode = useState(initialMode);

    Widget tile(String label, AlbumUserRole role, Key key) {
      return ListTile(
        key: key,
        title: Text(label),
        trailing: selected.value == role ? Icon(Icons.check, color: context.colorScheme.primary) : null,
        onTap: () {
          selected.value = role;
          onSelect(role);
        },
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        MatchModeToggle(
          mode: pickerMode.value,
          onChanged: (mode) {
            pickerMode.value = mode;
            onModeChanged?.call(mode);
          },
        ),
        tile(context.t.owner, AlbumUserRole.owner, const Key('search_i_am_owner')),
        tile(context.t.role_editor, AlbumUserRole.editor, const Key('search_i_am_editor')),
        tile(context.t.role_viewer, AlbumUserRole.viewer, const Key('search_i_am_viewer')),
      ],
    );
  }
}
