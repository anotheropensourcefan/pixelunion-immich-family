import 'package:flutter/material.dart';
import 'package:immich_mobile/domain/models/album/album.model.dart';
import 'package:immich_mobile/extensions/build_context_extensions.dart';
import 'package:immich_mobile/generated/translations.g.dart';
import 'package:immich_mobile/models/search/search_filter.model.dart';

Widget? searchSharedWithFilterChip(BuildContext context, SearchFilter filter) {
  if (filter.sharedWithMe) {
    return Text(context.t.shared_with_me, style: context.textTheme.labelLarge);
  }
  if (filter.sharedWithUserId == null) {
    return null;
  }
  final name = filter.sharedWithUserName;
  final label = name != null && name.isNotEmpty
      ? context.t.shared_with_partner(partner: name)
      : context.t.search_filter_shared_with;
  return Text(label, style: context.textTheme.labelLarge);
}

Widget? searchIAmFilterChip(BuildContext context, SearchFilter filter) {
  return switch (filter.iAmRole) {
    AlbumUserRole.owner => Text(context.t.album_filter_i_am_owner, style: context.textTheme.labelLarge),
    AlbumUserRole.editor => Text(context.t.album_filter_i_am_editor, style: context.textTheme.labelLarge),
    AlbumUserRole.viewer => Text(context.t.album_filter_i_am_viewer, style: context.textTheme.labelLarge),
    null => null,
  };
}

Future<T> showFilterBottomSheet<T>({
  required BuildContext context,
  required Widget child,
  bool isScrollControlled = false,
  bool isDismissible = true,
}) async {
  return await showModalBottomSheet(
    context: context,
    isScrollControlled: isScrollControlled,
    useSafeArea: false,
    isDismissible: isDismissible,
    showDragHandle: isDismissible,
    builder: (BuildContext context) {
      return child;
    },
  );
}
