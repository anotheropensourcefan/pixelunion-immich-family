import 'package:flutter/material.dart';
import 'package:immich_mobile/domain/models/album/album.model.dart';
import 'package:immich_mobile/extensions/datetime_extensions.dart';
import 'package:immich_mobile/generated/translations.g.dart';
import 'package:immich_mobile/models/search/search_filter.model.dart';
import 'package:immich_mobile/widgets/search/search_filter/match_mode_toggle.dart';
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
  if (filter.rating.rating.isSome) {
    labels.add(
      searchFilterChipLabel(
        context.t.rating_count(count: filter.rating.rating.unwrapOrNull ?? 0),
        filter.rating.mode,
        context,
      ),
    );
  }
  if (filter.display.notInAlbum != SearchDisplayMode.off) {
    labels.add(
      filter.display.notInAlbum == SearchDisplayMode.exclude
          ? context.t.search_filter_excluded(name: context.t.search_filter_display_option_not_in_album)
          : context.t.search_filter_display_option_not_in_album,
    );
  }
  if (filter.display.archive != SearchDisplayMode.off) {
    labels.add(
      filter.display.archive == SearchDisplayMode.exclude
          ? context.t.search_filter_excluded(name: context.t.archive)
          : context.t.archive,
    );
  }
  if (filter.display.favorite != SearchDisplayMode.off) {
    labels.add(
      filter.display.favorite == SearchDisplayMode.exclude
          ? context.t.search_filter_excluded(name: context.t.favorite)
          : context.t.favorite,
    );
  }
  if (filter.sharedWithMe) {
    labels.add(context.t.shared_with_me);
  } else if (filter.sharedWithUserName != null && filter.sharedWithUserName!.isNotEmpty) {
    labels.add(context.t.shared_with_partner(partner: filter.sharedWithUserName!));
  } else if (filter.sharedWithUserId != null) {
    labels.add(context.t.search_filter_shared_with);
  }
  if (filter.iAmRole != null) {
    labels.add(switch (filter.iAmRole!) {
      AlbumUserRole.owner => context.t.album_filter_i_am_owner,
      AlbumUserRole.editor => context.t.album_filter_i_am_editor,
      AlbumUserRole.viewer => context.t.album_filter_i_am_viewer,
    });
  }

  return labels;
}
