import 'dart:async';
import 'package:auto_route/auto_route.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_hooks/flutter_hooks.dart' hide Store;
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:immich_mobile/constants/enums.dart';
import 'package:immich_mobile/data/store.dart';
import 'package:immich_mobile/domain/models/album/album.model.dart';
import 'package:immich_mobile/domain/models/asset/base_asset.model.dart';
import 'package:immich_mobile/domain/models/timeline.model.dart';
import 'package:immich_mobile/domain/services/timeline.service.dart';
import 'package:immich_mobile/extensions/build_context_extensions.dart';
import 'package:immich_mobile/generated/translations.g.dart';
import 'package:immich_mobile/models/search/search_filter.model.dart';
import 'package:immich_mobile/presentation/pages/search/paginated_search.provider.dart';
import 'package:immich_mobile/presentation/widgets/bottom_sheet/general_bottom_sheet.widget.dart';
import 'package:immich_mobile/presentation/widgets/search/quick_date_picker.dart';
import 'package:immich_mobile/presentation/widgets/timeline/timeline.widget.dart';
import 'package:immich_mobile/providers/infrastructure/album.provider.dart';
import 'package:immich_mobile/providers/infrastructure/auto_album.provider.dart';
import 'package:immich_mobile/providers/infrastructure/timeline.provider.dart';
import 'package:immich_mobile/providers/search/search_input_focus.provider.dart';
import 'package:immich_mobile/providers/server_info.provider.dart';
import 'package:immich_mobile/routing/router.dart';
import 'package:immich_mobile/widgets/common/feature_check.dart';
import 'package:immich_mobile/widgets/common/search_field.dart';
import 'package:immich_mobile/widgets/search/search_filter/album_picker.dart';
import 'package:immich_mobile/widgets/search/search_filter/camera_picker.dart';
import 'package:immich_mobile/widgets/search/search_filter/display_option_picker.dart';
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

@RoutePage()
class SearchPage extends HookConsumerWidget {
  const SearchPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final serverFeatures = ref.watch(serverInfoProvider.select((v) => v.serverFeatures));
    // Stays null until the user picks a type, so the default follows the server features once they are loaded
    final selectedTextSearchType = useState<TextSearchType?>(null);
    final textSearchType =
        selectedTextSearchType.value ?? (serverFeatures.smartSearch ? TextSearchType.context : TextSearchType.filename);
    final searchHintText = switch (textSearchType) {
      TextSearchType.context => context.t.sunrise_on_the_beach,
      TextSearchType.filename => context.t.file_name_or_extension,
      TextSearchType.description => context.t.search_by_description_example,
      TextSearchType.ocr => context.t.search_by_ocr_example,
    };
    final textSearchController = useTextEditingController();
    final filter = useState<SearchFilter>(
      SearchFilter(
        people: {},
        albums: {},
        location: const SearchLocationFilter(),
        camera: const SearchCameraFilter(),
        date: const SearchDateFilter(),
        display: const SearchDisplayFilters(),
        rating: const SearchRatingFilter(),
        mediaType: AssetType.other,
        language: "${context.locale.languageCode}-${context.locale.countryCode}",
        tags: {},
      ),
    );

    final dateInputFilter = useState<DateFilterInputModel?>(null);
    final dateMatchMode = useState(SearchMatchMode.include);
    final textMatchMode = useState(SearchMatchMode.include);

    final peopleCurrentFilterWidget = useState<Widget?>(null);
    final albumCurrentFilterWidget = useState<Widget?>(null);
    final dateRangeCurrentFilterWidget = useState<Widget?>(null);
    final cameraCurrentFilterWidget = useState<Widget?>(null);
    final locationCurrentFilterWidget = useState<Widget?>(null);
    final tagCurrentFilterWidget = useState<Widget?>(null);
    final mediaTypeCurrentFilterWidget = useState<Widget?>(null);
    final ratingCurrentFilterWidget = useState<Widget?>(null);
    final displayOptionCurrentFilterWidget = useState<Widget?>(null);
    final sharedWithCurrentFilterWidget = useState<Widget?>(null);
    final iAmCurrentFilterWidget = useState<Widget?>(null);

    final userPreferences = ref.watch(Store.userMetadata.preferences()).valueOrNull;

    void search(SearchFilter f) {
      if (f == filter.value) {
        return;
      }

      filter.value = f;
      ref.read(currentSearchFilterProvider.notifier).setFilter(f.isEmpty ? null : f);

      ref.read(paginatedSearchProvider.notifier).clear();

      if (!f.isEmpty) {
        unawaited(ref.read(paginatedSearchProvider.notifier).search(f));
      }
    }

    void loadMoreSearchResults() {
      unawaited(ref.read(paginatedSearchProvider.notifier).search(filter.value));
    }

    void applyPreFilter(SearchFilter preFilter) {
      if (!context.mounted) {
        return;
      }

      textSearchController.clear();
      textMatchMode.value = SearchMatchMode.include;
      if (preFilter.context != null && preFilter.context!.isNotEmpty) {
        selectedTextSearchType.value = TextSearchType.context;
        textSearchController.text = preFilter.context!;
      } else if (preFilter.filename != null && preFilter.filename!.isNotEmpty) {
        selectedTextSearchType.value = TextSearchType.filename;
        textSearchController.text = preFilter.filename!;
        textMatchMode.value = preFilter.filenameMode;
      } else if (preFilter.description != null && preFilter.description!.isNotEmpty) {
        selectedTextSearchType.value = TextSearchType.description;
        textSearchController.text = preFilter.description!;
        textMatchMode.value = preFilter.descriptionMode;
      } else if (preFilter.ocr != null && preFilter.ocr!.isNotEmpty) {
        selectedTextSearchType.value = TextSearchType.ocr;
        textSearchController.text = preFilter.ocr!;
      }
      final peopleLabels = [
        if (preFilter.noPeople) context.t.search_filter_no_people,
        ...preFilter.people.map((selection) {
          final name = selection.person.name != '' ? selection.person.name : context.t.no_name;
          if (preFilter.onlyThisPerson && selection.mode == SearchMatchMode.include) {
            return context.t.search_filter_only_this_person;
          }
          return searchFilterChipLabel(name, selection.mode, context);
        }),
      ];
      peopleCurrentFilterWidget.value = peopleLabels.isNotEmpty
          ? Text(peopleLabels.join(', '), style: context.textTheme.labelLarge)
          : null;
      albumCurrentFilterWidget.value = preFilter.albums.isNotEmpty
          ? Text(
              preFilter.albums
                  .map((selection) => searchFilterChipLabel(selection.album.name, selection.mode, context))
                  .join(', '),
              style: context.textTheme.labelLarge,
            )
          : null;
      dateMatchMode.value = preFilter.date.mode;
      dateRangeCurrentFilterWidget.value = preFilter.date.isSet
          ? Text(
              searchFilterChipLabel(
                [
                  if (preFilter.date.takenAfter != null)
                    preFilter.date.takenAfter!.toLocal().toIso8601String().split('T').first,
                  if (preFilter.date.takenBefore != null)
                    preFilter.date.takenBefore!.toLocal().toIso8601String().split('T').first,
                ].join(' – '),
                preFilter.date.mode,
                context,
              ),
              style: context.textTheme.labelLarge,
            )
          : null;
      cameraCurrentFilterWidget.value = preFilter.camera.isSet
          ? Text(
              searchFilterChipLabel(
                '${preFilter.camera.make ?? ''} ${preFilter.camera.model ?? ''}'.trim(),
                preFilter.camera.mode,
                context,
              ),
              style: context.textTheme.labelLarge,
            )
          : null;
      mediaTypeCurrentFilterWidget.value = preFilter.mediaType != AssetType.other
          ? Text(
              searchFilterChipLabel(
                preFilter.mediaType == AssetType.image ? context.t.image : context.t.video,
                preFilter.mediaTypeMode,
                context,
              ),
              style: context.textTheme.labelLarge,
            )
          : null;
      ratingCurrentFilterWidget.value = preFilter.rating.rating.isSome
          ? Text(
              searchFilterChipLabel(
                context.t.rating_count(count: preFilter.rating.rating.unwrapOrNull ?? 0),
                preFilter.rating.mode,
                context,
              ),
              style: context.textTheme.labelLarge,
            )
          : null;
      final displayLabels = [
        if (preFilter.display.notInAlbum != SearchDisplayMode.off)
          preFilter.display.notInAlbum == SearchDisplayMode.exclude
              ? context.t.search_filter_excluded(name: context.t.search_filter_display_option_not_in_album)
              : context.t.search_filter_display_option_not_in_album,
        if (preFilter.display.archive != SearchDisplayMode.off)
          preFilter.display.archive == SearchDisplayMode.exclude
              ? context.t.search_filter_excluded(name: context.t.archive)
              : context.t.archive,
        if (preFilter.display.favorite != SearchDisplayMode.off)
          preFilter.display.favorite == SearchDisplayMode.exclude
              ? context.t.search_filter_excluded(name: context.t.favorite)
              : context.t.favorite,
      ];
      displayOptionCurrentFilterWidget.value = displayLabels.isNotEmpty
          ? Text(displayLabels.join(', '), style: context.textTheme.labelLarge)
          : null;
      final locationText = [
        if (preFilter.location.country != null) preFilter.location.country!,
        if (preFilter.location.state != null) preFilter.location.state!,
        if (preFilter.location.city != null) preFilter.location.city!,
      ];
      locationCurrentFilterWidget.value = locationText.isNotEmpty
          ? Text(
              searchFilterChipLabel(locationText.join(', '), preFilter.location.mode, context),
              style: context.textTheme.labelLarge,
            )
          : null;
      final tagLabel = (preFilter.tags ?? const <SearchTagSelection>{})
          .map((selection) => searchFilterChipLabel(selection.tag.value, selection.mode, context))
          .join(', ');
      tagCurrentFilterWidget.value = tagLabel.isNotEmpty ? Text(tagLabel, style: context.textTheme.labelLarge) : null;
      sharedWithCurrentFilterWidget.value = searchSharedWithFilterChip(context, preFilter);
      iAmCurrentFilterWidget.value = searchIAmFilterChip(context, preFilter);
      if (preFilter == filter.value) {
        ref.read(currentSearchFilterProvider.notifier).setFilter(preFilter.isEmpty ? null : preFilter);
        return;
      }
      search(preFilter);
    }

    // TODO: Use ref.listen with `fireImmediately` in the new riverpod version.
    final preFilter = ref.watch(searchPreFilterProvider);
    useEffect(() {
      if (preFilter == null) {
        return null;
      }

      unawaited(Future.microtask(() => applyPreFilter(preFilter)));

      return null;
    }, [preFilter]);

    void showSharedWithPicker() {
      SearchSharedWithSelection? selection;
      if (filter.value.sharedWithMe) {
        selection = const SearchSharedWithSelection.me();
      } else if (filter.value.sharedWithUserId != null) {
        selection = SearchSharedWithSelection.personRef(
          userId: filter.value.sharedWithUserId!,
          userName: filter.value.sharedWithUserName ?? '',
        );
      }

      void handleOnSelect(SearchSharedWithSelection? value) {
        selection = value;
      }

      void handleClear() {
        sharedWithCurrentFilterWidget.value = null;
        search(filter.value.copyWith(sharedWithMe: false, sharedWithUserId: null, sharedWithUserName: null));
      }

      void handleApply() {
        final selected = selection;
        if (selected == null) {
          handleClear();
          return;
        }

        final next = selected.isMe
            ? filter.value.copyWith(sharedWithMe: true, sharedWithUserId: null, sharedWithUserName: null)
            : filter.value.copyWith(
                sharedWithMe: false,
                sharedWithUserId: selected.userId,
                sharedWithUserName: (selected.userName != null && selected.userName!.isNotEmpty)
                    ? selected.userName
                    : filter.value.sharedWithUserName,
              );
        sharedWithCurrentFilterWidget.value = searchSharedWithFilterChip(context, next);
        search(next);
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
              onSearch: handleApply,
              onClear: handleClear,
              child: SearchSharedWithPicker(
                onSelect: handleOnSelect,
                initialSharedWithMe: filter.value.sharedWithMe,
                initialUserId: filter.value.sharedWithUserId,
              ),
            ),
          ),
        ),
      );
    }

    void showIAmPicker() {
      var role = filter.value.iAmRole;

      void handleOnSelect(AlbumUserRole? value) {
        role = value;
      }

      void handleClear() {
        iAmCurrentFilterWidget.value = null;
        search(filter.value.copyWith(iAmRole: null));
      }

      void handleApply() {
        final next = filter.value.copyWith(iAmRole: role);
        iAmCurrentFilterWidget.value = searchIAmFilterChip(context, next);
        search(next);
      }

      unawaited(
        showFilterBottomSheet(
          context: context,
          isScrollControlled: true,
          child: FilterBottomSheetScaffold(
            title: context.t.search_filter_i_am,
            onSearch: handleApply,
            onClear: handleClear,
            child: SearchIAmRolePicker(onSelect: handleOnSelect, initialRole: filter.value.iAmRole),
          ),
        ),
      );
    }

    void showAlbumPicker() {
      var albums = filter.value.albums;

      void handleOnSelect(Set<SearchAlbumSelection> value) {
        albums = value;
      }

      void handleClear() {
        albumCurrentFilterWidget.value = null;
        search(filter.value.copyWith(albums: {}));
      }

      void handleApply() {
        final label = albums
            .map((selection) => searchFilterChipLabel(selection.album.name, selection.mode, context))
            .join(', ');
        albumCurrentFilterWidget.value = label.isNotEmpty ? Text(label, style: context.textTheme.labelLarge) : null;
        search(filter.value.copyWith(albums: albums));
      }

      unawaited(
        showFilterBottomSheet(
          context: context,
          isScrollControlled: true,
          child: FractionallySizedBox(
            heightFactor: 0.8,
            child: FilterBottomSheetScaffold(
              title: context.t.search_filter_albums_title,
              expanded: true,
              onSearch: handleApply,
              onClear: handleClear,
              child: AlbumPicker(onSelect: handleOnSelect, initialSelection: filter.value.albums),
            ),
          ),
        ),
      );
    }

    void showPeoplePicker() {
      var people = filter.value.people;
      var onlyThisPerson = filter.value.onlyThisPerson;
      var noPeople = filter.value.noPeople;

      void handleOnSelect(PeoplePickerSelection value) {
        people = value.people;
        onlyThisPerson = value.onlyThisPerson;
        noPeople = value.noPeople;
      }

      void handleClear() {
        peopleCurrentFilterWidget.value = null;
        search(filter.value.copyWith(people: {}, onlyThisPerson: false, noPeople: false));
      }

      void handleApply() {
        final labels = [
          if (noPeople) context.t.search_filter_no_people,
          ...people.map((selection) {
            final name = selection.person.name != '' ? selection.person.name : context.t.no_name;
            if (onlyThisPerson && selection.mode == SearchMatchMode.include) {
              return context.t.search_filter_only_this_person;
            }
            return searchFilterChipLabel(name, selection.mode, context);
          }),
        ];
        peopleCurrentFilterWidget.value = labels.isNotEmpty
            ? Text(labels.join(', '), style: context.textTheme.labelLarge)
            : null;
        search(filter.value.copyWith(people: people, onlyThisPerson: onlyThisPerson, noPeople: noPeople));
      }

      unawaited(
        showFilterBottomSheet(
          context: context,
          isScrollControlled: true,
          child: FractionallySizedBox(
            heightFactor: 0.8,
            child: FilterBottomSheetScaffold(
              title: context.t.search_filter_people_title,
              expanded: true,
              onSearch: handleApply,
              onClear: handleClear,
              child: PeoplePicker(
                onSelect: handleOnSelect,
                initialSelection: filter.value.people,
                initialOnlyThisPerson: filter.value.onlyThisPerson,
                initialNoPeople: filter.value.noPeople,
              ),
            ),
          ),
        ),
      );
    }

    void showTagPicker() {
      var tags = filter.value.tags ?? const <SearchTagSelection>{};

      void handleOnSelect(Set<SearchTagSelection> value) {
        tags = value;
      }

      void handleClear() {
        tagCurrentFilterWidget.value = null;
        search(filter.value.copyWith(tags: const {}));
      }

      void handleApply() {
        final label = tags
            .map((selection) => searchFilterChipLabel(selection.tag.value, selection.mode, context))
            .join(', ');
        tagCurrentFilterWidget.value = label.isNotEmpty ? Text(label, style: context.textTheme.labelLarge) : null;
        search(filter.value.copyWith(tags: tags));
      }

      unawaited(
        showFilterBottomSheet(
          context: context,
          isScrollControlled: true,
          child: FractionallySizedBox(
            heightFactor: 0.8,
            child: FilterBottomSheetScaffold(
              title: context.t.search_filter_tags_title,
              expanded: true,
              onSearch: handleApply,
              onClear: handleClear,
              child: SearchTagPicker(onSelect: handleOnSelect, initialSelection: tags),
            ),
          ),
        ),
      );
    }

    void showLocationPicker() {
      var location = filter.value.location;

      void handleOnSelect(SearchLocationFilter value) {
        location = value;
      }

      void handleClear() {
        locationCurrentFilterWidget.value = null;
        search(filter.value.copyWith(location: const SearchLocationFilter()));
      }

      void handleApply() {
        final locationText = [
          if (location.country != null) location.country!,
          if (location.state != null) location.state!,
          if (location.city != null) location.city!,
        ];
        locationCurrentFilterWidget.value = locationText.isNotEmpty
            ? Text(
                searchFilterChipLabel(locationText.join(', '), location.mode, context),
                style: context.textTheme.labelLarge,
              )
            : null;
        search(filter.value.copyWith(location: location));
      }

      unawaited(
        showFilterBottomSheet(
          context: context,
          isScrollControlled: true,
          isDismissible: true,
          child: FilterBottomSheetScaffold(
            title: context.t.search_filter_location_title,
            onSearch: handleApply,
            onClear: handleClear,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 16.0),
              child: Container(
                padding: EdgeInsets.only(bottom: context.viewInsets.bottom),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16.0),
                  child: LocationPicker(onSelected: handleOnSelect, filter: filter.value.location),
                ),
              ),
            ),
          ),
        ),
      );
    }

    void showCameraPicker() {
      var camera = filter.value.camera;

      void handleOnSelect(SearchCameraFilter value) {
        camera = value;
      }

      void handleClear() {
        cameraCurrentFilterWidget.value = null;
        search(filter.value.copyWith(camera: const SearchCameraFilter()));
      }

      void handleApply() {
        final make = camera.make ?? '';
        final model = camera.model ?? '';
        cameraCurrentFilterWidget.value = (make.isNotEmpty || model.isNotEmpty)
            ? Text(
                searchFilterChipLabel('$make $model'.trim(), camera.mode, context),
                style: context.textTheme.labelLarge,
              )
            : null;
        search(filter.value.copyWith(camera: camera));
      }

      unawaited(
        showFilterBottomSheet(
          context: context,
          isScrollControlled: true,
          isDismissible: true,
          child: FilterBottomSheetScaffold(
            title: context.t.search_filter_camera_title,
            onSearch: handleApply,
            onClear: handleClear,
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: CameraPicker(onSelect: handleOnSelect, filter: filter.value.camera),
            ),
          ),
        ),
      );
    }

    void datePicked(DateFilterInputModel? selectedDate) {
      dateInputFilter.value = selectedDate;
      if (selectedDate == null) {
        dateRangeCurrentFilterWidget.value = null;
        dateMatchMode.value = SearchMatchMode.include;
        search(filter.value.copyWith(date: const SearchDateFilter()));
        return;
      }

      final date = selectedDate.asDateTimeRange();
      dateRangeCurrentFilterWidget.value = Text(
        searchFilterChipLabel(selectedDate.asHumanReadable(context), dateMatchMode.value, context),
        style: context.textTheme.labelLarge,
      );
      search(
        filter.value.copyWith(
          date: SearchDateFilter(
            takenAfter: date.start,
            takenBefore: date.end.add(const Duration(hours: 23, minutes: 59, seconds: 59)),
            mode: dateMatchMode.value,
          ),
        ),
      );
    }

    Future<void> showDatePicker() async {
      final firstDate = DateTime(1900);
      final lastDate = DateTime.now();

      var dateRange = DateTimeRange(
        start: filter.value.date.takenAfter ?? lastDate,
        end: filter.value.date.takenBefore ?? lastDate,
      );

      // datePicked() may increase the date, this will make the date picker fail an assertion
      // Fixup the end date to be at most now.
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
        datePicked(null);
      } else {
        datePicked(CustomDateFilter.fromRange(date));
      }
    }

    void showQuickDatePicker() {
      unawaited(
        showFilterBottomSheet(
          context: context,
          child: FilterBottomSheetScaffold(
            title: context.t.pick_date_range,
            expanded: true,
            onClear: () => datePicked(null),
            child: Column(
              children: [
                MatchModeToggle(mode: dateMatchMode.value, onChanged: (mode) => dateMatchMode.value = mode),
                Expanded(
                  child: QuickDatePicker(
                    currentInput: dateInputFilter.value,
                    onRequestPicker: () {
                      ContextHelper(context).pop();
                      unawaited(showDatePicker());
                    },
                    onSelect: (date) {
                      ContextHelper(context).pop();
                      datePicked(date);
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    // MEDIA PICKER
    void showMediaTypePicker() {
      var mediaType = filter.value.mediaType;
      var mediaTypeMode = filter.value.mediaTypeMode;

      void handleOnSelected(AssetType assetType, SearchMatchMode mode) {
        mediaType = assetType;
        mediaTypeMode = mode;
      }

      void handleClear() {
        mediaTypeCurrentFilterWidget.value = null;
        search(filter.value.copyWith(mediaType: AssetType.other, mediaTypeMode: SearchMatchMode.include));
      }

      void handleApply() {
        mediaTypeCurrentFilterWidget.value = mediaType != AssetType.other
            ? Text(
                searchFilterChipLabel(
                  mediaType == AssetType.image ? context.t.image : context.t.video,
                  mediaTypeMode,
                  context,
                ),
                style: context.textTheme.labelLarge,
              )
            : null;
        search(filter.value.copyWith(mediaType: mediaType, mediaTypeMode: mediaTypeMode));
      }

      unawaited(
        showFilterBottomSheet(
          context: context,
          child: FilterBottomSheetScaffold(
            title: context.t.search_filter_media_type_title,
            onSearch: handleApply,
            onClear: handleClear,
            child: MediaTypePicker(
              onSelect: handleOnSelected,
              filter: filter.value.mediaType,
              mode: filter.value.mediaTypeMode,
            ),
          ),
        ),
      );
    }

    // STAR RATING PICKER
    void showStarRatingPicker() {
      var rating = filter.value.rating;

      void handleOnSelected(SearchRatingFilter value) {
        rating = value;
      }

      void handleClear() {
        ratingCurrentFilterWidget.value = null;
        search(filter.value.copyWith(rating: const SearchRatingFilter()));
      }

      void handleApply() {
        ratingCurrentFilterWidget.value = rating.rating.isSome
            ? Text(
                searchFilterChipLabel(
                  context.t.rating_count(count: rating.rating.unwrapOrNull ?? 0),
                  rating.mode,
                  context,
                ),
                style: context.textTheme.labelLarge,
              )
            : null;
        search(filter.value.copyWith(rating: rating));
      }

      unawaited(
        showFilterBottomSheet(
          context: context,
          isScrollControlled: true,
          child: FilterBottomSheetScaffold(
            title: context.t.rating,
            onSearch: handleApply,
            onClear: handleClear,
            child: StarRatingPicker(onSelect: handleOnSelected, filter: filter.value.rating),
          ),
        ),
      );
    }

    // DISPLAY OPTION
    void showDisplayOptionPicker() {
      var display = filter.value.display;

      void handleOnSelect(Map<DisplayOption, SearchDisplayMode> value) {
        display = display.copyWith(
          notInAlbum: value[DisplayOption.notInAlbum] ?? display.notInAlbum,
          archive: value[DisplayOption.archive] ?? display.archive,
          favorite: value[DisplayOption.favorite] ?? display.favorite,
        );
      }

      void handleClear() {
        displayOptionCurrentFilterWidget.value = null;
        search(filter.value.copyWith(display: const SearchDisplayFilters()));
      }

      void handleApply() {
        String displayLabel(String name, SearchDisplayMode mode) {
          return mode == SearchDisplayMode.exclude ? context.t.search_filter_excluded(name: name) : name;
        }

        final filterText = [
          if (display.notInAlbum != SearchDisplayMode.off)
            displayLabel(context.t.search_filter_display_option_not_in_album, display.notInAlbum),
          if (display.archive != SearchDisplayMode.off) displayLabel(context.t.archive, display.archive),
          if (display.favorite != SearchDisplayMode.off) displayLabel(context.t.favorite, display.favorite),
        ];
        displayOptionCurrentFilterWidget.value = filterText.isNotEmpty
            ? Text(filterText.join(', '), style: context.textTheme.labelLarge)
            : null;
        search(filter.value.copyWith(display: display));
      }

      unawaited(
        showFilterBottomSheet(
          context: context,
          child: FilterBottomSheetScaffold(
            title: context.t.display_options,
            onSearch: handleApply,
            onClear: handleClear,
            child: DisplayOptionPicker(onSelect: handleOnSelect, filter: filter.value.display),
          ),
        ),
      );
    }

    void handleTextSubmitted(String value) => search(switch (textSearchType) {
      TextSearchType.context => filter.value.copyWith(
        filename: '',
        context: value,
        description: '',
        ocr: '',
        filenameMode: SearchMatchMode.include,
        descriptionMode: SearchMatchMode.include,
      ),
      TextSearchType.filename => filter.value.copyWith(
        filename: value,
        context: '',
        description: '',
        ocr: '',
        filenameMode: textMatchMode.value,
      ),
      TextSearchType.description => filter.value.copyWith(
        filename: '',
        context: '',
        description: value,
        ocr: '',
        descriptionMode: textMatchMode.value,
      ),
      TextSearchType.ocr => filter.value.copyWith(filename: '', context: '', description: '', ocr: value),
    });

    IconData getSearchPrefixIcon() => switch (textSearchType) {
      TextSearchType.context => Icons.image_search_rounded,
      TextSearchType.filename => Icons.abc_rounded,
      TextSearchType.description => Icons.text_snippet_outlined,
      TextSearchType.ocr => Icons.document_scanner_outlined,
    };

    return Scaffold(
      resizeToAvoidBottomInset: false,
      appBar: AppBar(
        automaticallyImplyLeading: true,
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16.0),
            child: MenuAnchor(
              style: MenuStyle(
                elevation: const WidgetStatePropertyAll(1),
                shape: WidgetStateProperty.all(
                  const RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(24))),
                ),
                padding: const WidgetStatePropertyAll(EdgeInsets.all(4)),
              ),
              builder: (BuildContext context, MenuController controller, Widget? child) {
                return IconButton(
                  onPressed: () {
                    if (controller.isOpen) {
                      controller.close();
                    } else {
                      controller.open();
                    }
                  },
                  icon: const Icon(Icons.more_vert_rounded),
                  tooltip: context.t.show_text_search_menu,
                );
              },
              menuChildren: [
                FeatureCheck(
                  feature: (features) => features.smartSearch,
                  child: MenuItemButton(
                    child: ListTile(
                      leading: const Icon(Icons.image_search_rounded),
                      title: Text(
                        context.t.search_by_context,
                        style: context.textTheme.bodyLarge?.copyWith(
                          fontWeight: FontWeight.w500,
                          color: textSearchType == TextSearchType.context ? context.colorScheme.primary : null,
                        ),
                      ),
                      selectedColor: context.colorScheme.primary,
                      selected: textSearchType == TextSearchType.context,
                    ),
                    onPressed: () {
                      selectedTextSearchType.value = TextSearchType.context;
                    },
                  ),
                ),
                MenuItemButton(
                  child: ListTile(
                    leading: const Icon(Icons.abc_rounded),
                    title: Text(
                      context.t.search_filter_filename,
                      style: context.textTheme.bodyLarge?.copyWith(
                        fontWeight: FontWeight.w500,
                        color: textSearchType == TextSearchType.filename ? context.colorScheme.primary : null,
                      ),
                    ),
                    selectedColor: context.colorScheme.primary,
                    selected: textSearchType == TextSearchType.filename,
                  ),
                  onPressed: () {
                    selectedTextSearchType.value = TextSearchType.filename;
                  },
                ),
                MenuItemButton(
                  child: ListTile(
                    leading: const Icon(Icons.text_snippet_outlined),
                    title: Text(
                      context.t.search_by_description,
                      style: context.textTheme.bodyLarge?.copyWith(
                        fontWeight: FontWeight.w500,
                        color: textSearchType == TextSearchType.description ? context.colorScheme.primary : null,
                      ),
                    ),
                    selectedColor: context.colorScheme.primary,
                    selected: textSearchType == TextSearchType.description,
                  ),
                  onPressed: () {
                    selectedTextSearchType.value = TextSearchType.description;
                  },
                ),
                FeatureCheck(
                  feature: (features) => features.ocr,
                  child: MenuItemButton(
                    child: ListTile(
                      leading: const Icon(Icons.document_scanner_outlined),
                      title: Text(
                        context.t.search_by_ocr,
                        style: context.textTheme.bodyLarge?.copyWith(
                          fontWeight: FontWeight.w500,
                          color: textSearchType == TextSearchType.ocr ? context.colorScheme.primary : null,
                        ),
                      ),
                      selectedColor: context.colorScheme.primary,
                      selected: textSearchType == TextSearchType.ocr,
                    ),
                    onPressed: () {
                      selectedTextSearchType.value = TextSearchType.ocr;
                    },
                  ),
                ),
              ],
            ),
          ),
        ],
        title: DecoratedBox(
          decoration: BoxDecoration(
            border: Border.all(color: context.colorScheme.onSurface.withAlpha(0), width: 0),
            borderRadius: const BorderRadius.all(Radius.circular(24)),
            gradient: LinearGradient(
              colors: [
                context.colorScheme.primary.withValues(alpha: 0.075),
                context.colorScheme.primary.withValues(alpha: 0.09),
                context.colorScheme.primary.withValues(alpha: 0.075),
              ],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
          child: SearchField(
            hintText: searchHintText,
            key: const Key('search_text_field'),
            controller: textSearchController,
            contentPadding: filter.value.assetId != null ? const EdgeInsets.only(left: 24) : const EdgeInsets.all(8),
            prefixIcon: filter.value.assetId != null
                ? null
                : Icon(getSearchPrefixIcon(), color: context.colorScheme.primary),
            onSubmitted: handleTextSubmitted,
            focusNode: ref.watch(searchInputFocusProvider),
          ),
        ),
      ),
      body: CustomScrollView(
        slivers: [
          if (ref.watch(autoAlbumEditProvider) != null)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                child: Text(
                  context.t.auto_album_editing(
                    album: () {
                      final albumId = ref.watch(autoAlbumEditProvider);
                      final albums = ref.watch(remoteAlbumProvider.select((state) => state.albums));
                      for (final album in albums) {
                        if (album.id == albumId) {
                          return album.name;
                        }
                      }
                      return '';
                    }(),
                  ),
                  style: context.textTheme.bodyMedium,
                ),
              ),
            ),
          if (textSearchType == TextSearchType.filename || textSearchType == TextSearchType.description)
            SliverToBoxAdapter(
              child: MatchModeToggle(
                mode: textMatchMode.value,
                onChanged: (mode) {
                  textMatchMode.value = mode;
                  final currentText = textSearchController.text;
                  if (currentText.isEmpty) {
                    return;
                  }
                  search(
                    textSearchType == TextSearchType.filename
                        ? filter.value.copyWith(filenameMode: mode)
                        : filter.value.copyWith(descriptionMode: mode),
                  );
                },
              ),
            ),
          SliverPadding(
            padding: const EdgeInsets.only(top: 12.0, bottom: 4.0),
            sliver: SliverToBoxAdapter(
              child: SizedBox(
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
                      currentFilter: peopleCurrentFilterWidget.value,
                    ),
                    SearchFilterChip(
                      key: const Key('albums_chip'),
                      icon: Icons.photo_album_outlined,
                      onTap: showAlbumPicker,
                      label: context.t.albums,
                      currentFilter: albumCurrentFilterWidget.value,
                    ),
                    SearchFilterChip(
                      key: const Key('shared_with_chip'),
                      icon: Icons.group_outlined,
                      onTap: showSharedWithPicker,
                      label: context.t.search_filter_shared_with,
                      currentFilter: sharedWithCurrentFilterWidget.value,
                    ),
                    SearchFilterChip(
                      key: const Key('i_am_chip'),
                      icon: Icons.badge_outlined,
                      onTap: showIAmPicker,
                      label: context.t.search_filter_i_am,
                      currentFilter: iAmCurrentFilterWidget.value,
                    ),
                    SearchFilterChip(
                      icon: Icons.location_on_outlined,
                      onTap: showLocationPicker,
                      label: context.t.search_filter_location,
                      currentFilter: locationCurrentFilterWidget.value,
                    ),
                    if (userPreferences?.tagsEnabled ?? false)
                      SearchFilterChip(
                        icon: Icons.sell_outlined,
                        onTap: showTagPicker,
                        label: context.t.tags,
                        currentFilter: tagCurrentFilterWidget.value,
                      ),
                    SearchFilterChip(
                      icon: Icons.camera_alt_outlined,
                      onTap: showCameraPicker,
                      label: context.t.camera,
                      currentFilter: cameraCurrentFilterWidget.value,
                    ),
                    SearchFilterChip(
                      icon: Icons.date_range_outlined,
                      onTap: showQuickDatePicker,
                      label: context.t.search_filter_date,
                      currentFilter: dateRangeCurrentFilterWidget.value,
                    ),
                    SearchFilterChip(
                      key: const Key('media_type_chip'),
                      icon: Icons.video_collection_outlined,
                      onTap: showMediaTypePicker,
                      label: context.t.search_filter_media_type,
                      currentFilter: mediaTypeCurrentFilterWidget.value,
                    ),
                    if (userPreferences?.ratingsEnabled ?? false)
                      SearchFilterChip(
                        icon: Icons.star_outline_rounded,
                        onTap: showStarRatingPicker,
                        label: context.t.search_filter_star_rating,
                        currentFilter: ratingCurrentFilterWidget.value,
                      ),
                    SearchFilterChip(
                      icon: Icons.display_settings_outlined,
                      onTap: showDisplayOptionPicker,
                      label: context.t.search_filter_display_options,
                      currentFilter: displayOptionCurrentFilterWidget.value,
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (filter.value.isEmpty)
            const _SearchSuggestions()
          else
            _SearchResultGrid(onScrollEnd: () => loadMoreSearchResults()),
        ],
      ),
    );
  }
}

class _SearchResultGrid extends ConsumerWidget {
  final VoidCallback onScrollEnd;

  const _SearchResultGrid({required this.onScrollEnd});

  bool _onScrollUpdateNotification(ScrollNotification notification) {
    final metrics = notification.metrics;

    if (metrics.axis != Axis.vertical) {
      return false;
    }

    final isBottomSheet = notification.context?.findAncestorWidgetOfExactType<DraggableScrollableSheet>() != null;
    final remaining = metrics.maxScrollExtent - metrics.pixels;

    if (remaining < metrics.viewportDimension && !isBottomSheet) {
      onScrollEnd();
    }

    return false;
  }

  Widget? _bottomWidget(BuildContext context, {required bool isLoading, required bool hasMore}) {
    if (isLoading) {
      return const SliverFillRemaining(
        hasScrollBody: false,
        child: Padding(
          padding: EdgeInsets.all(32),
          child: Center(child: CircularProgressIndicator()),
        ),
      );
    }

    if (hasMore) {
      return null;
    }

    return SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 32),
        child: Center(
          child: Text(
            context.t.search_no_more_result,
            style: context.textTheme.bodyMedium?.copyWith(color: context.colorScheme.onSurfaceVariant),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hasAssets = ref.watch(paginatedSearchProvider.select((s) => s.assets.isNotEmpty));
    final isLoading = ref.watch(paginatedSearchProvider.select((s) => s.isLoading));
    final hasMore = ref.watch(paginatedSearchProvider.select((s) => s.nextPage != null));

    if (!hasAssets && !isLoading) {
      return const _SearchNoResults();
    }

    return NotificationListener<ScrollUpdateNotification>(
      onNotification: _onScrollUpdateNotification,
      child: SliverFillRemaining(
        child: ProviderScope(
          overrides: [
            timelineServiceProvider.overrideWith((ref) {
              final notifier = ref.read(paginatedSearchProvider.notifier);
              final service = ref
                  .watch(timelineFactoryProvider)
                  .fromAssetStream(
                    () => ref.read(paginatedSearchProvider).assets,
                    notifier.assetCount,
                    TimelineOrigin.search,
                  );
              ref.onDispose(service.dispose);
              return service;
            }),
          ],
          child: Timeline(
            groupBy: GroupAssetsBy.none,
            appBar: null,
            bottomSheet: const GeneralBottomSheet(minChildSize: 0.20),
            snapToMonth: false,
            loadingWidget: const SizedBox.shrink(),
            bottomSliverWidget: _bottomWidget(context, isLoading: isLoading, hasMore: hasMore),
          ),
        ),
      ),
    );
  }
}

class _SearchNoResults extends StatelessWidget {
  const _SearchNoResults();

  @override
  Widget build(BuildContext context) {
    return SliverFillRemaining(
      hasScrollBody: false,
      child: Container(
        alignment: Alignment.center,
        padding: const EdgeInsets.all(48),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.search_off_rounded, size: 72, color: context.colorScheme.onSurfaceVariant),
            const SizedBox(height: 24),
            Text(
              context.t.search_no_result,
              textAlign: TextAlign.center,
              style: context.textTheme.bodyLarge?.copyWith(color: context.colorScheme.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }
}

class _SearchSuggestions extends StatelessWidget {
  const _SearchSuggestions();

  @override
  Widget build(BuildContext context) {
    return SliverToBoxAdapter(
      child: ListView(
        shrinkWrap: true,
        children: [
          const SizedBox(height: 40),
          Center(
            child: Image.asset(
              context.isDarkTheme ? 'assets/polaroid-dark.png' : 'assets/polaroid-light.png',
              height: 125,
            ),
          ),
          const SizedBox(height: 16),
          Center(child: Text(context.t.search_page_search_photos_videos, style: context.textTheme.labelLarge)),
          const SizedBox(height: 32),
          const Padding(padding: EdgeInsets.symmetric(horizontal: 16), child: _QuickLinkList()),
        ],
      ),
    );
  }
}

class _QuickLinkList extends StatelessWidget {
  const _QuickLinkList();

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: const BorderRadius.all(Radius.circular(20)),
        border: Border.all(color: context.colorScheme.outline.withAlpha(10), width: 1),
        gradient: LinearGradient(
          colors: [
            context.colorScheme.primary.withAlpha(10),
            context.colorScheme.primary.withAlpha(15),
            context.colorScheme.primary.withAlpha(20),
          ],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ),
      ),
      child: ListView(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        children: [
          _QuickLink(
            title: context.t.recently_taken,
            icon: Icons.schedule_outlined,
            isTop: true,
            onTap: () => context.pushRoute(const RecentlyTakenRoute()),
          ),
          _QuickLink(
            title: context.t.recently_added,
            icon: Icons.upload_outlined,
            onTap: () => context.pushRoute(const RecentlyAddedRoute()),
          ),
          _QuickLink(
            title: context.t.videos,
            icon: Icons.play_circle_outline_rounded,
            onTap: () => context.pushRoute(const VideoRoute()),
          ),
          _QuickLink(
            title: context.t.favorites,
            icon: Icons.favorite_border_rounded,
            isBottom: true,
            onTap: () => context.pushRoute(const FavoriteRoute()),
          ),
        ],
      ),
    );
  }
}

class _QuickLink extends StatelessWidget {
  final String title;
  final IconData icon;
  final VoidCallback onTap;
  final bool isTop;
  final bool isBottom;

  const _QuickLink({
    required this.title,
    required this.icon,
    required this.onTap,
    this.isTop = false,
    this.isBottom = false,
  });

  @override
  Widget build(BuildContext context) {
    final borderRadius = BorderRadius.only(
      topLeft: Radius.circular(isTop ? 20 : 0),
      topRight: Radius.circular(isTop ? 20 : 0),
      bottomLeft: Radius.circular(isBottom ? 20 : 0),
      bottomRight: Radius.circular(isBottom ? 20 : 0),
    );

    return ListTile(
      shape: RoundedRectangleBorder(borderRadius: borderRadius),
      leading: Icon(icon, size: 26),
      title: Text(title, style: context.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w500)),
      onTap: onTap,
    );
  }
}
