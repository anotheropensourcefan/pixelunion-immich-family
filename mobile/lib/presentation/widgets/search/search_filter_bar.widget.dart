import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_hooks/flutter_hooks.dart' hide Store;
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:immich_mobile/data/store.dart';
import 'package:immich_mobile/domain/models/asset/base_asset.model.dart';
import 'package:immich_mobile/extensions/build_context_extensions.dart';
import 'package:immich_mobile/generated/translations.g.dart';
import 'package:immich_mobile/models/search/search_filter.model.dart';
import 'package:immich_mobile/presentation/widgets/search/quick_date_picker.dart';
import 'package:immich_mobile/widgets/search/search_filter/album_picker.dart';
import 'package:immich_mobile/widgets/search/search_filter/camera_picker.dart';
import 'package:immich_mobile/widgets/search/search_filter/filter_bottom_sheet_scaffold.dart';
import 'package:immich_mobile/widgets/search/search_filter/location_picker.dart';
import 'package:immich_mobile/widgets/search/search_filter/match_mode_toggle.dart';
import 'package:immich_mobile/widgets/search/search_filter/media_type_picker.dart';
import 'package:immich_mobile/widgets/search/search_filter/people_picker.dart';
import 'package:immich_mobile/widgets/search/search_filter/search_filter_chip.dart';
import 'package:immich_mobile/widgets/search/search_filter/search_filter_utils.dart';
import 'package:immich_mobile/widgets/search/search_filter/search_i_am_role_picker.dart';
import 'package:immich_mobile/widgets/search/search_filter/search_shared_with_picker.dart';
import 'package:immich_mobile/widgets/search/search_filter/search_tag_picker.dart';
import 'package:immich_mobile/widgets/search/search_filter/star_rating_picker.dart';

class SearchFilterBar extends HookConsumerWidget {
  const SearchFilterBar({super.key, required this.filter, required this.onChanged});

  final SearchFilter filter;
  final ValueChanged<SearchFilter> onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final userPreferences = ref.watch(Store.userMetadata.preferences()).valueOrNull;
    final dateInputFilter = useState<DateFilterInputModel?>(null);
    final dateMatchMode = useState(filter.date.mode);

    void emit(SearchFilter next) => onChanged(next.syncedDisplay());

    String? dateText() {
      if (!filter.date.isSet) {
        return null;
      }
      if (dateInputFilter.value != null) {
        return dateInputFilter.value!.asHumanReadable(context);
      }
      return [
        if (filter.date.takenAfter != null) filter.date.takenAfter!.toLocal().toIso8601String().split('T').first,
        if (filter.date.takenBefore != null) filter.date.takenBefore!.toLocal().toIso8601String().split('T').first,
      ].join(' – ');
    }

    void showSharedWithPicker() {
      SearchSharedWithSelection? selection;
      var mode = filter.sharedWithMode;
      if (filter.sharedWithMe) {
        selection = const SearchSharedWithSelection.me();
      } else if (filter.sharedWithUserId != null) {
        selection = SearchSharedWithSelection.personRef(
          userId: filter.sharedWithUserId!,
          userName: filter.sharedWithUserName ?? '',
        );
      }

      unawaited(
        showFilterBottomSheet(
          context: context,
          isScrollControlled: true,
          child: FractionallySizedBox(
            heightFactor: 0.8,
            child: FilterBottomSheetScaffold(
              title: context.t.search_filter_shared_with,
              expanded: true,
              onSearch: () {
                final selected = selection;
                if (selected == null) {
                  emit(filter.copyWith(sharedWithMe: false, sharedWithUserId: null, sharedWithUserName: null));
                  return;
                }
                emit(
                  selected.isMe
                      ? filter.copyWith(
                          sharedWithMe: true,
                          sharedWithUserId: null,
                          sharedWithUserName: null,
                          sharedWithMode: mode,
                        )
                      : filter.copyWith(
                          sharedWithMe: false,
                          sharedWithUserId: selected.userId,
                          sharedWithUserName: (selected.userName != null && selected.userName!.isNotEmpty)
                              ? selected.userName
                              : filter.sharedWithUserName,
                          sharedWithMode: mode,
                        ),
                );
              },
              onClear: () => emit(
                filter.copyWith(
                  sharedWithMe: false,
                  sharedWithUserId: null,
                  sharedWithUserName: null,
                  sharedWithMode: SearchMatchMode.include,
                ),
              ),
              child: SearchSharedWithPicker(
                onSelect: (value) => selection = value,
                initialSharedWithMe: filter.sharedWithMe,
                initialUserId: filter.sharedWithUserId,
                initialMode: filter.sharedWithMode,
                onModeChanged: (value) => mode = value,
              ),
            ),
          ),
        ),
      );
    }

    void showIAmPicker() {
      var role = filter.iAmRole;
      var mode = filter.iAmMode;

      unawaited(
        showFilterBottomSheet(
          context: context,
          isScrollControlled: true,
          child: FilterBottomSheetScaffold(
            title: context.t.search_filter_i_am,
            onSearch: () => emit(filter.copyWith(iAmRole: role, iAmMode: mode)),
            onClear: () => emit(filter.copyWith(iAmRole: null, iAmMode: SearchMatchMode.include)),
            child: SearchIAmRolePicker(
              onSelect: (value) => role = value,
              initialRole: filter.iAmRole,
              initialMode: filter.iAmMode,
              onModeChanged: (value) => mode = value,
            ),
          ),
        ),
      );
    }

    void showAlbumPicker() {
      var albums = filter.albums;
      var inAlbum = filter.inAlbumFilter;

      unawaited(
        showFilterBottomSheet(
          context: context,
          isScrollControlled: true,
          child: FractionallySizedBox(
            heightFactor: 0.8,
            child: FilterBottomSheetScaffold(
              title: context.t.search_filter_albums_title,
              expanded: true,
              onSearch: () => emit(filter.copyWith(albums: albums, inAlbum: inAlbum)),
              onClear: () => emit(filter.copyWith(albums: {}, inAlbum: SearchDisplayMode.off)),
              child: AlbumPicker(
                onSelect: (value) => albums = value,
                initialSelection: filter.albums,
                initialInAlbum: filter.inAlbumFilter,
                onInAlbumChanged: (value) => inAlbum = value,
              ),
            ),
          ),
        ),
      );
    }

    void showPeoplePicker() {
      var people = filter.people;
      var onlyThisPerson = filter.onlyThisPerson;
      var noPeople = filter.noPeople;

      unawaited(
        showFilterBottomSheet(
          context: context,
          isScrollControlled: true,
          child: FractionallySizedBox(
            heightFactor: 0.8,
            child: FilterBottomSheetScaffold(
              title: context.t.search_filter_people_title,
              expanded: true,
              onSearch: () => emit(filter.copyWith(people: people, onlyThisPerson: onlyThisPerson, noPeople: noPeople)),
              onClear: () => emit(filter.copyWith(people: {}, onlyThisPerson: false, noPeople: false)),
              child: PeoplePicker(
                onSelect: (value) {
                  people = value.people;
                  onlyThisPerson = value.onlyThisPerson;
                  noPeople = value.noPeople;
                },
                initialSelection: filter.people,
                initialOnlyThisPerson: filter.onlyThisPerson,
                initialNoPeople: filter.noPeople,
              ),
            ),
          ),
        ),
      );
    }

    void showTagPicker() {
      var tags = filter.tags ?? const <SearchTagSelection>{};

      unawaited(
        showFilterBottomSheet(
          context: context,
          isScrollControlled: true,
          child: FractionallySizedBox(
            heightFactor: 0.8,
            child: FilterBottomSheetScaffold(
              title: context.t.search_filter_tags_title,
              expanded: true,
              onSearch: () => emit(filter.copyWith(tags: tags)),
              onClear: () => emit(filter.copyWith(tags: const {})),
              child: SearchTagPicker(onSelect: (value) => tags = value, initialSelection: tags),
            ),
          ),
        ),
      );
    }

    void showLocationPicker() {
      var location = filter.location;

      unawaited(
        showFilterBottomSheet(
          context: context,
          isScrollControlled: true,
          isDismissible: true,
          child: FilterBottomSheetScaffold(
            title: context.t.search_filter_location_title,
            onSearch: () => emit(filter.copyWith(location: location)),
            onClear: () => emit(filter.copyWith(location: const SearchLocationFilter())),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 16.0),
              child: Container(
                padding: EdgeInsets.only(bottom: context.viewInsets.bottom),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16.0),
                  child: LocationPicker(onSelected: (value) => location = value, filter: filter.location),
                ),
              ),
            ),
          ),
        ),
      );
    }

    void showCameraPicker() {
      var camera = filter.camera;

      unawaited(
        showFilterBottomSheet(
          context: context,
          isScrollControlled: true,
          isDismissible: true,
          child: FilterBottomSheetScaffold(
            title: context.t.search_filter_camera_title,
            onSearch: () => emit(filter.copyWith(camera: camera)),
            onClear: () => emit(filter.copyWith(camera: const SearchCameraFilter())),
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: CameraPicker(onSelect: (value) => camera = value, filter: filter.camera),
            ),
          ),
        ),
      );
    }

    var pendingArchive = filter.archiveFilter;

    void datePicked(DateFilterInputModel? selectedDate, {SearchDisplayMode? archive}) {
      dateInputFilter.value = selectedDate;
      final nextArchive = archive ?? filter.archiveFilter;
      if (selectedDate == null) {
        dateMatchMode.value = SearchMatchMode.include;
        emit(filter.copyWith(date: SearchDateFilter(archive: nextArchive)));
        return;
      }

      final date = selectedDate.asDateTimeRange();
      emit(
        filter.copyWith(
          date: SearchDateFilter(
            takenAfter: date.start,
            takenBefore: date.end.add(const Duration(hours: 23, minutes: 59, seconds: 59)),
            mode: dateMatchMode.value,
            archive: nextArchive,
          ),
        ),
      );
    }

    Future<void> showDatePicker() async {
      final firstDate = DateTime(1900);
      final lastDate = DateTime.now();

      var dateRange = DateTimeRange(
        start: filter.date.takenAfter ?? lastDate,
        end: filter.date.takenBefore ?? lastDate,
      );

      if (dateRange.end.isAfter(lastDate)) {
        dateRange = DateTimeRange(start: dateRange.start, end: lastDate);
      }

      final date = await showDateRangePicker(
        context: context,
        firstDate: firstDate,
        lastDate: lastDate,
        currentDate: DateTime.now(),
        initialDateRange: dateRange,
        helpText: context.t.search_filter_date_title,
        cancelText: context.t.cancel,
        confirmText: context.t.select,
        saveText: context.t.save,
        errorFormatText: context.t.invalid_date_format,
        errorInvalidText: context.t.invalid_date,
        fieldStartHintText: context.t.start_date,
        fieldEndHintText: context.t.end_date,
        initialEntryMode: DatePickerEntryMode.calendar,
        keyboardType: TextInputType.text,
      );

      if (date == null) {
        datePicked(null, archive: pendingArchive);
      } else {
        datePicked(CustomDateFilter.fromRange(date), archive: pendingArchive);
      }
    }

    void showQuickDatePicker() {
      var archive = filter.archiveFilter;
      pendingArchive = archive;
      var archiveMode = archive == SearchDisplayMode.exclude ? SearchMatchMode.exclude : SearchMatchMode.include;

      unawaited(
        showFilterBottomSheet(
          context: context,
          child: FilterBottomSheetScaffold(
            title: context.t.pick_date_range,
            expanded: true,
            onSearch: () => emit(filter.copyWith(date: filter.date.copyWith(archive: archive, mode: dateMatchMode.value))),
            onClear: () => datePicked(null, archive: SearchDisplayMode.off),
            child: StatefulBuilder(
              builder: (context, setSheetState) {
                return Column(
                  children: [
                    MatchModeToggle(
                      mode: dateMatchMode.value,
                      onChanged: (mode) {
                        dateMatchMode.value = mode;
                        archiveMode = mode;
                        if (archive != SearchDisplayMode.off) {
                          archive = mode == SearchMatchMode.include
                              ? SearchDisplayMode.include
                              : SearchDisplayMode.exclude;
                        }
                        setSheetState(() {});
                      },
                    ),
                    CheckboxListTile(
                      key: const Key('date_in_archive'),
                      title: Text(context.t.search_filter_in_archive),
                      subtitle: archive == SearchDisplayMode.exclude ? Text(context.t.search_filter_exclude) : null,
                      value: archive != SearchDisplayMode.off,
                      onChanged: (_) {
                        final target = archiveMode == SearchMatchMode.include
                            ? SearchDisplayMode.include
                            : SearchDisplayMode.exclude;
                        archive = archive == target ? SearchDisplayMode.off : target;
                        setSheetState(() {});
                      },
                    ),
                    Expanded(
                      child: QuickDatePicker(
                        currentInput: dateInputFilter.value,
                        onRequestPicker: () {
                          pendingArchive = archive;
                          context.pop();
                          unawaited(showDatePicker());
                        },
                        onSelect: (date) {
                          context.pop();
                          datePicked(date, archive: archive);
                        },
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      );
    }

    void showMediaTypePicker() {
      var mediaType = filter.mediaType;
      var mediaTypeMode = filter.mediaTypeMode;

      unawaited(
        showFilterBottomSheet(
          context: context,
          child: FilterBottomSheetScaffold(
            title: context.t.search_filter_media_type_title,
            onSearch: () => emit(filter.copyWith(mediaType: mediaType, mediaTypeMode: mediaTypeMode)),
            onClear: () => emit(filter.copyWith(mediaType: AssetType.other, mediaTypeMode: SearchMatchMode.include)),
            child: MediaTypePicker(
              onSelect: (assetType, mode) {
                mediaType = assetType;
                mediaTypeMode = mode;
              },
              filter: filter.mediaType,
              mode: filter.mediaTypeMode,
            ),
          ),
        ),
      );
    }

    void showStarRatingPicker() {
      var rating = filter.rating.copyWith(favorite: filter.favoriteFilter);

      unawaited(
        showFilterBottomSheet(
          context: context,
          isScrollControlled: true,
          child: FilterBottomSheetScaffold(
            title: context.t.rating,
            onSearch: () => emit(filter.copyWith(rating: rating)),
            onClear: () => emit(filter.copyWith(rating: const SearchRatingFilter())),
            child: StarRatingPicker(
              onSelect: (value) => rating = value,
              filter: rating,
              showRating: userPreferences?.ratingsEnabled ?? false,
            ),
          ),
        ),
      );
    }

    final peopleLabels = [
      if (filter.noPeople) context.t.search_filter_no_people,
      ...filter.people.map((selection) {
        final name = selection.person.name != '' ? selection.person.name : context.t.no_name;
        if (filter.onlyThisPerson && selection.mode == SearchMatchMode.include) {
          return context.t.search_filter_only_this_person;
        }
        return searchFilterChipLabel(name, selection.mode, context);
      }),
    ];
    final albumLabel = searchAlbumChipLabel(filter, context);
    final dateLabel = searchDateChipLabel(filter, context, dateText: dateText());
    final ratingLabel = searchRatingAndFavoriteChipLabel(filter, context);
    final locationText = [
      if (filter.location.country != null) filter.location.country!,
      if (filter.location.state != null) filter.location.state!,
      if (filter.location.city != null) filter.location.city!,
    ];
    final tagLabel = (filter.tags ?? const <SearchTagSelection>{})
        .map((selection) => searchFilterChipLabel(selection.tag.value, selection.mode, context))
        .join(', ');

    Widget chipLabel(String label) => Text(label, style: context.textTheme.labelLarge);

    return SizedBox(
      height: 50,
      child: ListView(
        key: const Key('search_filter_chip_list'),
        shrinkWrap: true,
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        children: [
          SearchFilterChip(
            icon: Icons.people_alt_outlined,
            onTap: showPeoplePicker,
            label: context.t.people,
            currentFilter: peopleLabels.isNotEmpty ? chipLabel(peopleLabels.join(', ')) : null,
          ),
          SearchFilterChip(
            key: const Key('albums_chip'),
            icon: Icons.photo_album_outlined,
            onTap: showAlbumPicker,
            label: context.t.albums,
            currentFilter: albumLabel != null ? chipLabel(albumLabel) : null,
          ),
          SearchFilterChip(
            key: const Key('shared_with_chip'),
            icon: Icons.group_outlined,
            onTap: showSharedWithPicker,
            label: context.t.search_filter_shared_with,
            currentFilter: searchSharedWithFilterChip(context, filter),
          ),
          SearchFilterChip(
            key: const Key('i_am_chip'),
            icon: Icons.badge_outlined,
            onTap: showIAmPicker,
            label: context.t.search_filter_i_am,
            currentFilter: searchIAmFilterChip(context, filter),
          ),
          SearchFilterChip(
            icon: Icons.location_on_outlined,
            onTap: showLocationPicker,
            label: context.t.search_filter_location,
            currentFilter: locationText.isNotEmpty
                ? chipLabel(searchFilterChipLabel(locationText.join(', '), filter.location.mode, context))
                : null,
          ),
          if (userPreferences?.tagsEnabled ?? false)
            SearchFilterChip(
              icon: Icons.sell_outlined,
              onTap: showTagPicker,
              label: context.t.tags,
              currentFilter: tagLabel.isNotEmpty ? chipLabel(tagLabel) : null,
            ),
          SearchFilterChip(
            icon: Icons.camera_alt_outlined,
            onTap: showCameraPicker,
            label: context.t.camera,
            currentFilter: filter.camera.isSet
                ? chipLabel(
                    searchFilterChipLabel(
                      '${filter.camera.make ?? ''} ${filter.camera.model ?? ''}'.trim(),
                      filter.camera.mode,
                      context,
                    ),
                  )
                : null,
          ),
          SearchFilterChip(
            icon: Icons.date_range_outlined,
            onTap: showQuickDatePicker,
            label: context.t.search_filter_date,
            currentFilter: dateLabel != null ? chipLabel(dateLabel) : null,
          ),
          SearchFilterChip(
            key: const Key('media_type_chip'),
            icon: Icons.video_collection_outlined,
            onTap: showMediaTypePicker,
            label: context.t.search_filter_media_type,
            currentFilter: filter.mediaType != AssetType.other
                ? chipLabel(
                    searchFilterChipLabel(
                      filter.mediaType == AssetType.image ? context.t.image : context.t.video,
                      filter.mediaTypeMode,
                      context,
                    ),
                  )
                : null,
          ),
          SearchFilterChip(
            key: const Key('star_rating_chip'),
            icon: Icons.star_outline_rounded,
            onTap: showStarRatingPicker,
            label: (userPreferences?.ratingsEnabled ?? false) ? context.t.search_filter_star_rating : context.t.favorite,
            currentFilter: ratingLabel != null ? chipLabel(ratingLabel) : null,
          ),
        ],
      ),
    );
  }
}
