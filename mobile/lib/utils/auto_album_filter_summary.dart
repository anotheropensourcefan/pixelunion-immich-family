import 'package:flutter/material.dart';
import 'package:immich_mobile/domain/models/album/album.model.dart';
import 'package:immich_mobile/extensions/datetime_extensions.dart';
import 'package:immich_mobile/generated/translations.g.dart';
import 'package:immich_mobile/models/search/search_filter.model.dart';
import 'package:immich_mobile/widgets/search/search_filter/match_mode_toggle.dart';
import 'package:immich_mobile/widgets/search/search_filter/search_filter_utils.dart';
import 'package:intl/intl.dart';

List<String> searchFilterSummary(SearchFilter filter, BuildContext context) {
  final labels = <String>[];

  if (filter.context != null && filter.context!.isNotEmpty) {
    labels.add(filter.context!);
  }
  if (filter.filename != null && filter.filename!.isNotEmpty) {
    labels.add(searchFilterChipLabel(filter.filename!, filter.filenameMode, context));
  }
  if (filter.description != null && filter.description!.isNotEmpty) {
    labels.add(searchFilterChipLabel(filter.description!, filter.descriptionMode, context));
  }
  if (filter.ocr != null && filter.ocr!.isNotEmpty) {
    labels.add(filter.ocr!);
  }
  if (filter.noPeople) {
    labels.add(context.t.search_filter_no_people);
  }
  for (final selection in filter.people) {
    final name = selection.person.name.isNotEmpty ? selection.person.name : context.t.no_name;
    if (filter.onlyThisPerson && selection.mode == SearchMatchMode.include) {
      labels.add(context.t.search_filter_only_this_person);
    } else {
      labels.add(searchFilterChipLabel(name, selection.mode, context));
    }
  }
  for (final selection in filter.albums) {
    labels.add(searchFilterChipLabel(selection.album.name, selection.mode, context));
  }
  if (filter.location.isSet) {
    final locationText = [
      if (filter.location.country != null) filter.location.country!,
      if (filter.location.state != null) filter.location.state!,
      if (filter.location.city != null) filter.location.city!,
    ].join(', ');
    labels.add(searchFilterChipLabel(locationText, filter.location.mode, context));
  }
  for (final selection in filter.tags ?? const <SearchTagSelection>{}) {
    labels.add(searchFilterChipLabel(selection.tag.value, selection.mode, context));
  }
  if (filter.camera.isSet) {
    labels.add(
      searchFilterChipLabel(
        '${filter.camera.make ?? ''} ${filter.camera.model ?? ''}'.trim(),
        filter.camera.mode,
        context,
      ),
    );
  }
  if (filter.date.isSet) {
    final start = filter.date.takenAfter;
    final end = filter.date.takenBefore;
    final locale = resolvedDateTimeLocale();
    final dateText = start != null && end != null
        ? context.t.search_filter_date_interval(
            start: DateFormat.yMMMd(locale).format(start.toLocal()),
            end: DateFormat.yMMMd(locale).format(end.toLocal()),
          )
        : DateFormat.yMMMd(locale).format((start ?? end)!.toLocal());
    labels.add(searchFilterChipLabel(dateText, filter.date.mode, context));
  }
  if (filter.mediaType != .other) {
    labels.add(
      searchFilterChipLabel(
        filter.mediaType == .image ? context.t.image : context.t.video,
        filter.mediaTypeMode,
        context,
      ),
    );
  }
  if (filter.rating.isRatingSet) {
    labels.add(searchRatingChipLabel(filter.rating, context));
  }
  if (filter.favoriteFilter != SearchDisplayMode.off) {
    labels.add(
      filter.favoriteFilter == SearchDisplayMode.exclude
          ? context.t.search_filter_excluded(name: context.t.favorite)
          : context.t.favorite,
    );
  }
  if (filter.inAlbumFilter != SearchDisplayMode.off) {
    labels.add(
      filter.inAlbumFilter == SearchDisplayMode.exclude
          ? context.t.search_filter_excluded(name: context.t.search_filter_in_album)
          : context.t.search_filter_in_album,
    );
  }
  if (filter.archiveFilter != SearchDisplayMode.off) {
    labels.add(
      filter.archiveFilter == SearchDisplayMode.exclude
          ? context.t.search_filter_excluded(name: context.t.search_filter_in_archive)
          : context.t.search_filter_in_archive,
    );
  }
  if (filter.sharedWithMe) {
    labels.add(
      searchFilterChipLabel(context.t.shared_with_me, filter.sharedWithMode, context),
    );
  } else if (filter.sharedWithUserName != null && filter.sharedWithUserName!.isNotEmpty) {
    labels.add(
      searchFilterChipLabel(
        context.t.shared_with_partner(partner: filter.sharedWithUserName!),
        filter.sharedWithMode,
        context,
      ),
    );
  } else if (filter.sharedWithUserId != null) {
    labels.add(searchFilterChipLabel(context.t.search_filter_shared_with, filter.sharedWithMode, context));
  }
  if (filter.iAmRole != null) {
    labels.add(
      searchFilterChipLabel(
        switch (filter.iAmRole!) {
          AlbumUserRole.owner => context.t.album_filter_i_am_owner,
          AlbumUserRole.editor => context.t.album_filter_i_am_editor,
          AlbumUserRole.viewer => context.t.album_filter_i_am_viewer,
        },
        filter.iAmMode,
        context,
      ),
    );
  }

  return labels;
}
