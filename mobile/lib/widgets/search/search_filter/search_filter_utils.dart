import 'package:flutter/material.dart';
import 'package:immich_mobile/domain/models/album/album.model.dart';
import 'package:immich_mobile/extensions/build_context_extensions.dart';
import 'package:immich_mobile/generated/translations.g.dart';
import 'package:immich_mobile/models/search/search_filter.model.dart';
import 'package:immich_mobile/widgets/search/search_filter/match_mode_toggle.dart';

String searchRatingChipLabel(SearchRatingFilter rating, BuildContext context) {
  final stars = rating.rating.unwrapOrNull;
  final starLabel = stars == null || stars == 0
      ? context.t.rating_count(count: 0)
      : List.filled(stars, '★').join();
  final compares = [
    if (rating.effectiveCompares.contains(SearchRatingCompare.less)) '−',
    if (rating.effectiveCompares.contains(SearchRatingCompare.equal)) '=',
    if (rating.effectiveCompares.contains(SearchRatingCompare.greater)) '+',
  ].join();
  return compares.isEmpty ? starLabel : '$starLabel $compares';
}

Widget? searchSharedWithFilterChip(BuildContext context, SearchFilter filter) {
  if (!filter.hasSharedWithFilter) {
    return null;
  }
  final name = filter.sharedWithMe
      ? context.t.shared_with_me
      : (filter.sharedWithUserName != null && filter.sharedWithUserName!.isNotEmpty)
      ? context.t.shared_with_partner(partner: filter.sharedWithUserName!)
      : context.t.search_filter_shared_with;
  return Text(searchFilterChipLabel(name, filter.sharedWithMode, context), style: context.textTheme.labelLarge);
}

Widget? searchIAmFilterChip(BuildContext context, SearchFilter filter) {
  final label = switch (filter.iAmRole) {
    AlbumUserRole.owner => context.t.album_filter_i_am_owner,
    AlbumUserRole.editor => context.t.album_filter_i_am_editor,
    AlbumUserRole.viewer => context.t.album_filter_i_am_viewer,
    null => null,
  };
  if (label == null) {
    return null;
  }
  return Text(searchFilterChipLabel(label, filter.iAmMode, context), style: context.textTheme.labelLarge);
}

String? searchRatingAndFavoriteChipLabel(SearchFilter filter, BuildContext context) {
  final labels = [
    if (filter.rating.isRatingSet) searchRatingChipLabel(filter.rating, context),
    if (filter.favoriteFilter != SearchDisplayMode.off)
      filter.favoriteFilter == SearchDisplayMode.exclude
          ? context.t.search_filter_excluded(name: context.t.favorite)
          : context.t.favorite,
  ];
  return labels.isEmpty ? null : labels.join(', ');
}

String? searchAlbumChipLabel(SearchFilter filter, BuildContext context) {
  final labels = [
    for (final selection in filter.albums) searchFilterChipLabel(selection.album.name, selection.mode, context),
    if (filter.inAlbumFilter != SearchDisplayMode.off)
      filter.inAlbumFilter == SearchDisplayMode.exclude
          ? context.t.search_filter_excluded(name: context.t.search_filter_in_album)
          : context.t.search_filter_in_album,
  ];
  return labels.isEmpty ? null : labels.join(', ');
}

String? searchDateChipLabel(SearchFilter filter, BuildContext context, {String? dateText}) {
  final labels = [
    if (filter.date.isSet && dateText != null) searchFilterChipLabel(dateText, filter.date.mode, context),
    if (filter.archiveFilter != SearchDisplayMode.off)
      filter.archiveFilter == SearchDisplayMode.exclude
          ? context.t.search_filter_excluded(name: context.t.search_filter_in_archive)
          : context.t.search_filter_in_archive,
  ];
  return labels.isEmpty ? null : labels.join(', ');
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
