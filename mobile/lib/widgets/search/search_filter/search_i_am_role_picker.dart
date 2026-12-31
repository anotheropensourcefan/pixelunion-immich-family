import 'package:flutter/material.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:immich_mobile/domain/models/album/album.model.dart';
import 'package:immich_mobile/extensions/build_context_extensions.dart';
import 'package:immich_mobile/generated/translations.g.dart';

class SearchIAmRolePicker extends HookWidget {
  const SearchIAmRolePicker({super.key, required this.onSelect, this.initialRole});

  final ValueChanged<AlbumUserRole?> onSelect;
  final AlbumUserRole? initialRole;

  @override
  Widget build(BuildContext context) {
    final selected = useState(initialRole);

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
        tile(context.t.owner, AlbumUserRole.owner, const Key('search_i_am_owner')),
        tile(context.t.role_editor, AlbumUserRole.editor, const Key('search_i_am_editor')),
        tile(context.t.role_viewer, AlbumUserRole.viewer, const Key('search_i_am_viewer')),
      ],
    );
  }
}
