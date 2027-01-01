import 'dart:async';
import 'dart:math';

import 'package:auto_route/auto_route.dart';
import 'package:flutter/material.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:immich_mobile/constants/enums.dart';
import 'package:immich_mobile/domain/models/album/album.model.dart';
import 'package:immich_mobile/domain/models/user.model.dart';
import 'package:immich_mobile/domain/utils/subalbum_name.dart';
import 'package:immich_mobile/extensions/build_context_extensions.dart';
import 'package:immich_mobile/extensions/theme_extensions.dart';
import 'package:immich_mobile/generated/translations.g.dart';
import 'package:immich_mobile/models/albums/album_search.model.dart';
import 'package:immich_mobile/models/search/search_filter.model.dart';
import 'package:immich_mobile/widgets/search/search_filter/match_mode_toggle.dart';
import 'package:immich_mobile/presentation/pages/user_selection.page.dart';
import 'package:immich_mobile/presentation/widgets/album/album_access_avatars.widget.dart';
import 'package:immich_mobile/presentation/widgets/album/album_tile.dart';
import 'package:immich_mobile/presentation/widgets/album/new_album_name_modal.widget.dart';
import 'package:immich_mobile/presentation/widgets/images/thumbnail.widget.dart';
import 'package:immich_mobile/providers/album/album_sort_by_options.provider.dart';
import 'package:immich_mobile/providers/asset_viewer/asset_viewer.provider.dart';
import 'package:immich_mobile/providers/infrastructure/album.provider.dart';
import 'package:immich_mobile/providers/infrastructure/asset.provider.dart';
import 'package:immich_mobile/providers/infrastructure/asset_share_overlay.provider.dart';
import 'package:immich_mobile/domain/utils/album_hidden_description.dart';
import 'package:immich_mobile/providers/infrastructure/album_folder_sync.provider.dart';
import 'package:immich_mobile/providers/infrastructure/auto_album.provider.dart';
import 'package:immich_mobile/providers/infrastructure/remote_album.provider.dart';
import 'package:immich_mobile/providers/infrastructure/settings.provider.dart';
import 'package:immich_mobile/providers/timeline/multiselect.provider.dart';
import 'package:immich_mobile/providers/user.provider.dart';
import 'package:immich_mobile/routing/router.dart';
import 'package:immich_mobile/utils/album_filter.utils.dart';
import 'package:immich_mobile/widgets/common/confirm_dialog.dart';
import 'package:immich_mobile/widgets/common/immich_toast.dart';
import 'package:immich_mobile/widgets/common/search_field.dart';
import 'package:immich_mobile/widgets/common/user_circle_avatar.dart';
import 'package:sliver_tools/sliver_tools.dart';

typedef AlbumSelectorCallback = void Function(RemoteAlbum album);

class AlbumSelector extends ConsumerStatefulWidget {
  final AlbumSelectorCallback onAlbumSelected;
  final Function? onKeyboardExpanded;
  final bool groupSubalbums;

  const AlbumSelector({super.key, required this.onAlbumSelected, this.onKeyboardExpanded, this.groupSubalbums = false});

  @override
  ConsumerState<AlbumSelector> createState() => _AlbumSelectorState();
}

class _AlbumSelectorState extends ConsumerState<AlbumSelector> {
  bool isGrid = false;
  final searchController = TextEditingController();
  final menuController = MenuController();
  final searchFocusNode = FocusNode();
  List<RemoteAlbum> sortedAlbums = [];
  List<RemoteAlbum> shownAlbums = [];

  AlbumFilter filter = const AlbumFilter(query: "", mode: QuickFilterMode.all);
  AlbumSort sort = const AlbumSort(mode: AlbumSortMode.lastModified, isReverse: true);
  String? sharedWithUserId;
  String? sharedWithUserName;
  AlbumKindFilter kindFilter = AlbumKindFilter.all;

  @override
  void initState() {
    super.initState();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      final albumConfig = ref.read(appConfigProvider).album;

      setState(() {
        sort = AlbumSort(mode: albumConfig.sortMode, isReverse: albumConfig.isReverse);
        isGrid = albumConfig.isGrid;
      });

      unawaited(ref.read(remoteAlbumProvider.notifier).refresh());
    });

    searchController.addListener(() {
      onSearch(searchController.text, filter.mode);
    });

    searchFocusNode.addListener(() {
      if (searchFocusNode.hasFocus) {
        widget.onKeyboardExpanded?.call();
      }
    });
  }

  void onSearch(String searchTerm, QuickFilterMode filterMode) {
    final userId = ref.read(currentUserProvider)?.id;
    filter = filter.copyWith(query: searchTerm, userId: userId, mode: filterMode);

    unawaited(filterAlbums());
  }

  void toggleViewMode() {
    setState(() {
      isGrid = !isGrid;
    });
    unawaited(ref.read(settingsProvider).write(.albumIsGrid, isGrid));
  }

  void changeFilter(QuickFilterMode mode) {
    setState(() {
      filter = filter.copyWith(mode: mode);
      if (mode != QuickFilterMode.sharedWithPerson) {
        sharedWithUserId = null;
        sharedWithUserName = null;
      }
      if (mode == QuickFilterMode.all || mode == QuickFilterMode.autoAlbums) {
        filter = filter.copyWith(accessExclude: false);
      }
    });

    unawaited(filterAlbums());
  }

  Future<void> pickSharedWith() async {
    final selected = await showModalBottomSheet<_SharedWithSelection>(
      context: context,
      isScrollControlled: true,
      builder: (context) => _AlbumSharedWithPicker(
        selectedMe: filter.mode == QuickFilterMode.sharedWithMe,
        selectedUserId: sharedWithUserId,
        exclude: filter.accessExclude,
      ),
    );

    if (selected == null || !mounted) {
      return;
    }

    final person = selected.user;
    if (person == null) {
      setState(() {
        filter = filter.copyWith(mode: QuickFilterMode.sharedWithMe, accessExclude: selected.exclude);
        sharedWithUserId = null;
        sharedWithUserName = null;
      });
      unawaited(filterAlbums());
      return;
    }

    setState(() {
      sharedWithUserId = person.id;
      sharedWithUserName = person.name;
      filter = filter.copyWith(mode: QuickFilterMode.sharedWithPerson, accessExclude: selected.exclude);
    });

    unawaited(filterAlbums());
  }

  Future<void> pickIAmRole() async {
    final selected = await showModalBottomSheet<_IAmRoleSelection>(
      context: context,
      builder: (context) => _AlbumIAmRolePicker(currentMode: filter.mode, exclude: filter.accessExclude),
    );

    if (selected == null || !mounted) {
      return;
    }

    setState(() {
      filter = filter.copyWith(mode: selected.mode, accessExclude: selected.exclude);
    });
    unawaited(filterAlbums());
  }

  Future<void> changeSort(AlbumSort sort) async {
    setState(() {
      this.sort = sort;
    });

    final metadata = ref.read(settingsProvider);
    await metadata.write(.albumSortMode, sort.mode);
    await metadata.write(.albumIsReverse, sort.isReverse);

    await sortAlbums();
  }

  void clearSearch() {
    setState(() {
      filter = filter.copyWith(mode: QuickFilterMode.all, query: null);
      sharedWithUserId = null;
      sharedWithUserName = null;
      searchController.clear();
    });

    unawaited(filterAlbums());
  }

  Future<void> sortAlbums() async {
    final sorted = await ref
        .read(remoteAlbumProvider.notifier)
        .sortAlbums(ref.read(remoteAlbumProvider).albums, sort.mode, isReverse: sort.isReverse);

    if (!mounted) {
      return;
    }

    setState(() {
      sortedAlbums = sorted;
    });

    // we need to re-filter the albums after sorting
    // so shownAlbums gets updated
    unawaited(filterAlbums());
  }

  Future<void> filterAlbums() async {
    final userId = filter.userId ?? ref.read(currentUserProvider)?.id;
    final access = ref.read(remoteAlbumAccessIndexProvider).valueOrNull;
    var filteredAlbums = ref
        .read(remoteAlbumProvider.notifier)
        .searchAlbums(
          sortedAlbums,
          filter.query ?? '',
          userId,
          filter.mode,
          access,
          sharedWithUserId,
          filter.accessExclude,
        );

    if (kindFilter == AlbumKindFilter.auto) {
      final autoAlbumIds = ref.read(autoAlbumProvider).keys.toSet();
      filteredAlbums = filteredAlbums.where((album) {
        return autoAlbumIds.contains(album.id) || AlbumHiddenDescription.parse(album.description).hasAuto;
      }).toList();
    } else if (kindFilter == AlbumKindFilter.sync) {
      filteredAlbums = filteredAlbums
          .where((album) => AlbumHiddenDescription.parse(album.description).hasSync)
          .toList();
    }

    if (widget.groupSubalbums && (filter.query ?? '').isEmpty) {
      filteredAlbums = SubalbumName.topLevelAlbums(filteredAlbums);
    }

    final companionIndex = ref.read(companionAlbumIndexProvider);
    filteredAlbums = companionIndex.expandSearchMatches(
      albums: sortedAlbums,
      filtered: filteredAlbums,
      query: filter.query ?? '',
    );
    filteredAlbums = companionIndex.hideCompanions(filteredAlbums);

    if (!mounted) {
      return;
    }

    setState(() {
      shownAlbums = filteredAlbums;
    });
  }

  @override
  void dispose() {
    searchController.dispose();
    searchFocusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final userId = ref.watch(currentUserProvider.select((user) => user?.id));
    ref.watch(remoteAlbumAccessIndexProvider);
    ref.watch(companionAlbumIndexProvider);
    ref.watch(autoAlbumProvider);

    // refilter and sort when albums change
    ref.listen(remoteAlbumProvider.select((state) => state.albums), (_, _) async {
      await sortAlbums();
    });
    ref.listen(remoteAlbumAccessIndexProvider, (_, _) {
      unawaited(filterAlbums());
    });
    ref.listen(companionAlbumIndexProvider, (_, _) {
      unawaited(filterAlbums());
    });
    ref.listen(autoAlbumProvider, (_, _) {
      unawaited(filterAlbums());
    });
    ref.listen(albumHiddenOptionsProvider, (_, _) {
      unawaited(filterAlbums());
    });

    return PopScope(
      onPopInvokedWithResult: (didPop, _) {
        menuController.close();
      },
      child: MultiSliver(
        children: [
          _SearchBar(
            searchController: searchController,
            searchFocusNode: searchFocusNode,
            onSearch: onSearch,
            filterMode: filter.mode,
            onClearSearch: clearSearch,
          ),
          _QuickFilterButtonRow(
            filterMode: filter.mode,
            sharedWithUserName: sharedWithUserName,
            onChangeFilter: changeFilter,
            onPickSharedWith: pickSharedWith,
            onPickIAmRole: pickIAmRole,
            onSearch: onSearch,
            searchController: searchController,
            showAutoAlbumsFilter: widget.groupSubalbums,
            accessExclude: filter.accessExclude,
            kindFilter: kindFilter,
            onChangeKindFilter: (value) {
              setState(() => kindFilter = value);
              unawaited(filterAlbums());
            },
          ),
          _QuickSortAndViewMode(
            isGrid: isGrid,
            onToggleViewMode: toggleViewMode,
            onSortChanged: changeSort,
            controller: menuController,
            currentSortMode: sort.mode,
            currentIsReverse: sort.isReverse,
          ),
          isGrid
              ? _AlbumGrid(albums: shownAlbums, userId: userId, onAlbumSelected: widget.onAlbumSelected)
              : _AlbumList(albums: shownAlbums, userId: userId, onAlbumSelected: widget.onAlbumSelected),
        ],
      ),
    );
  }
}

class _SortButton extends ConsumerStatefulWidget {
  const _SortButton(
    this.onSortChanged, {
    required this.initialSortMode,
    required this.initialIsReverse,
    this.controller,
  });

  final Future<void> Function(AlbumSort) onSortChanged;
  final MenuController? controller;
  final AlbumSortMode initialSortMode;
  final bool initialIsReverse;

  @override
  ConsumerState<_SortButton> createState() => _SortButtonState();
}

class _SortButtonState extends ConsumerState<_SortButton> {
  late AlbumSortMode albumSortOption;
  late bool albumSortIsReverse;
  bool isSorting = false;

  @override
  void initState() {
    super.initState();
    albumSortOption = widget.initialSortMode;
    albumSortIsReverse = widget.initialIsReverse;
  }

  @override
  void didUpdateWidget(_SortButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialSortMode != widget.initialSortMode || oldWidget.initialIsReverse != widget.initialIsReverse) {
      setState(() {
        albumSortOption = widget.initialSortMode;
        albumSortIsReverse = widget.initialIsReverse;
      });
    }
  }

  Future<void> onMenuTapped(AlbumSortMode sortMode) async {
    final selected = albumSortOption == sortMode;
    // Switch direction
    if (selected) {
      setState(() {
        albumSortIsReverse = !albumSortIsReverse;
        isSorting = true;
      });
    } else {
      setState(() {
        albumSortOption = sortMode;
        isSorting = true;
        // reset sort order to default state when switching option
        albumSortIsReverse = false;
      });
    }

    await widget.onSortChanged.call(AlbumSort(mode: albumSortOption, isReverse: albumSortIsReverse));

    setState(() {
      isSorting = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final effectiveOrder = albumSortOption.effectiveOrder(albumSortIsReverse);
    return MenuAnchor(
      controller: widget.controller,
      style: MenuStyle(
        elevation: const WidgetStatePropertyAll(1),
        shape: WidgetStateProperty.all(
          const RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(24))),
        ),
        padding: const WidgetStatePropertyAll(EdgeInsets.all(4)),
      ),
      consumeOutsideTap: true,
      menuChildren: AlbumSortMode.values
          .map(
            (sortMode) => MenuItemButton(
              leadingIcon: albumSortOption == sortMode
                  ? effectiveOrder == SortOrder.desc
                        ? Icon(
                            Icons.keyboard_arrow_down,
                            color: albumSortOption == sortMode
                                ? context.colorScheme.onPrimary
                                : context.colorScheme.onSurface,
                          )
                        : Icon(
                            Icons.keyboard_arrow_up_rounded,
                            color: albumSortOption == sortMode
                                ? context.colorScheme.onPrimary
                                : context.colorScheme.onSurface,
                          )
                  : const Icon(Icons.abc, color: Colors.transparent),
              onPressed: () => onMenuTapped(sortMode),
              style: ButtonStyle(
                padding: WidgetStateProperty.all(const EdgeInsets.fromLTRB(12, 12, 24, 12)),
                backgroundColor: WidgetStateProperty.all(
                  albumSortOption == sortMode ? context.colorScheme.primary : Colors.transparent,
                ),
                shape: WidgetStateProperty.all(
                  const RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(12))),
                ),
              ),
              child: Text(
                sortMode.label(context.t),
                style: context.textTheme.labelLarge?.copyWith(
                  color: albumSortOption == sortMode
                      ? context.colorScheme.onPrimary
                      : context.colorScheme.onSurface.withAlpha(185),
                ),
              ),
            ),
          )
          .toList(),
      builder: (context, controller, child) {
        return GestureDetector(
          onTap: () {
            if (controller.isOpen) {
              controller.close();
            } else {
              controller.open();
            }
          },
          child: Row(
            children: [
              Padding(
                padding: const EdgeInsets.only(right: 5),
                child: effectiveOrder == SortOrder.desc
                    ? Icon(Icons.keyboard_arrow_down, color: context.colorScheme.onSurface)
                    : Icon(Icons.keyboard_arrow_up_rounded, color: context.colorScheme.onSurface),
              ),
              Text(
                albumSortOption.label(context.t),
                style: context.textTheme.labelLarge?.copyWith(color: context.colorScheme.onSurface.withAlpha(225)),
              ),
              isSorting
                  ? SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: context.colorScheme.onSurface.withAlpha(225),
                      ),
                    )
                  : const SizedBox.shrink(),
            ],
          ),
        );
      },
    );
  }
}

class _SearchBar extends StatelessWidget {
  const _SearchBar({
    required this.searchController,
    required this.searchFocusNode,
    required this.onSearch,
    required this.filterMode,
    required this.onClearSearch,
  });

  final TextEditingController searchController;
  final FocusNode searchFocusNode;
  final void Function(String, QuickFilterMode) onSearch;
  final QuickFilterMode filterMode;
  final VoidCallback onClearSearch;

  @override
  Widget build(BuildContext context) {
    return SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      sliver: SliverToBoxAdapter(
        child: DecoratedBox(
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
              transform: const GradientRotation(0.5 * pi),
            ),
          ),
          child: SearchField(
            autofocus: false,
            contentPadding: const EdgeInsets.all(16),
            hintText: context.t.search_albums,
            prefixIcon: const Icon(Icons.search_rounded),
            suffixIcon: searchController.text.isNotEmpty
                ? IconButton(icon: const Icon(Icons.clear_rounded), onPressed: onClearSearch)
                : null,
            controller: searchController,
            onChanged: (_) => onSearch(searchController.text, filterMode),
            focusNode: searchFocusNode,
            onTapOutside: (_) => searchFocusNode.unfocus(),
          ),
        ),
      ),
    );
  }
}

class _QuickFilterButtonRow extends StatelessWidget {
  const _QuickFilterButtonRow({
    required this.filterMode,
    required this.onChangeFilter,
    required this.onPickSharedWith,
    required this.onPickIAmRole,
    required this.onSearch,
    required this.searchController,
    this.sharedWithUserName,
    this.showAutoAlbumsFilter = false,
    this.accessExclude = false,
    this.kindFilter = AlbumKindFilter.all,
    this.onChangeKindFilter,
  });

  final QuickFilterMode filterMode;
  final String? sharedWithUserName;
  final void Function(QuickFilterMode) onChangeFilter;
  final Future<void> Function() onPickSharedWith;
  final Future<void> Function() onPickIAmRole;
  final void Function(String, QuickFilterMode) onSearch;
  final TextEditingController searchController;
  final bool showAutoAlbumsFilter;
  final bool accessExclude;
  final AlbumKindFilter kindFilter;
  final void Function(AlbumKindFilter)? onChangeKindFilter;

  bool get _isSharedWithSelected =>
      filterMode == QuickFilterMode.sharedWithMe || filterMode == QuickFilterMode.sharedWithPerson;

  bool get _isIAmSelected =>
      filterMode == QuickFilterMode.myAlbums ||
      filterMode == QuickFilterMode.editor ||
      filterMode == QuickFilterMode.viewer;

  String _sharedWithLabel(BuildContext context) {
    final label = () {
      if (filterMode == QuickFilterMode.sharedWithMe) {
        return context.t.shared_with_me;
      }
      if (filterMode == QuickFilterMode.sharedWithPerson && sharedWithUserName != null) {
        return context.t.shared_with_partner(partner: sharedWithUserName!);
      }
      return context.t.shared_with;
    }();
    return accessExclude && _isSharedWithSelected ? context.t.search_filter_excluded(name: label) : label;
  }

  String _iAmLabel(BuildContext context) {
    final label = switch (filterMode) {
      QuickFilterMode.myAlbums => context.t.album_filter_i_am_owner,
      QuickFilterMode.editor => context.t.album_filter_i_am_editor,
      QuickFilterMode.viewer => context.t.album_filter_i_am_viewer,
      _ => context.t.album_filter_i_am,
    };
    return accessExclude && _isIAmSelected ? context.t.search_filter_excluded(name: label) : label;
  }

  @override
  Widget build(BuildContext context) {
    return SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      sliver: SliverToBoxAdapter(
        child: Wrap(
          spacing: 4,
          runSpacing: 4,
          children: [
            _QuickFilterButton(
              label: context.t.all,
              isSelected: filterMode == QuickFilterMode.all,
              onTap: () {
                onChangeFilter(QuickFilterMode.all);
                onSearch(searchController.text, QuickFilterMode.all);
              },
            ),
            _QuickFilterButton(
              label: _sharedWithLabel(context),
              isSelected: _isSharedWithSelected,
              showMenu: true,
              onTap: () {
                unawaited(onPickSharedWith());
              },
            ),
            _QuickFilterButton(
              label: _iAmLabel(context),
              isSelected: _isIAmSelected,
              showMenu: true,
              onTap: () {
                unawaited(onPickIAmRole());
              },
            ),
            if (showAutoAlbumsFilter)
              _QuickFilterButton(
                label: switch (kindFilter) {
                  AlbumKindFilter.auto => context.t.album_filter_kind_auto,
                  AlbumKindFilter.sync => context.t.album_filter_kind_sync,
                  AlbumKindFilter.all => context.t.album_filter_kind_all,
                },
                isSelected: kindFilter != AlbumKindFilter.all,
                showMenu: true,
                onTap: () {
                  unawaited(() async {
                    final selected = await showModalBottomSheet<AlbumKindFilter>(
                      context: context,
                      builder: (context) => SafeArea(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            ListTile(
                              title: Text(context.t.album_filter_kind_all),
                              onTap: () => Navigator.of(context).pop(AlbumKindFilter.all),
                            ),
                            ListTile(
                              title: Text(context.t.album_filter_kind_auto),
                              onTap: () => Navigator.of(context).pop(AlbumKindFilter.auto),
                            ),
                            ListTile(
                              title: Text(context.t.album_filter_kind_sync),
                              onTap: () => Navigator.of(context).pop(AlbumKindFilter.sync),
                            ),
                          ],
                        ),
                      ),
                    );
                    if (selected != null) {
                      onChangeKindFilter?.call(selected);
                    }
                  }());
                },
              ),
          ],
        ),
      ),
    );
  }
}

class _SharedWithSelection {
  const _SharedWithSelection.me({required this.exclude}) : user = null;
  const _SharedWithSelection.person(this.user, {required this.exclude});

  final UserDto? user;
  final bool exclude;
}

class _AlbumSharedWithPicker extends ConsumerStatefulWidget {
  const _AlbumSharedWithPicker({required this.selectedMe, this.selectedUserId, required this.exclude});

  final bool selectedMe;
  final String? selectedUserId;
  final bool exclude;

  @override
  ConsumerState<_AlbumSharedWithPicker> createState() => _AlbumSharedWithPickerState();
}

class _AlbumSharedWithPickerState extends ConsumerState<_AlbumSharedWithPicker> {
  late bool exclude = widget.exclude;

  @override
  Widget build(BuildContext context) {
    final usersAsync = ref.watch(usersProvider);

    return SafeArea(
      child: SizedBox(
        height: context.height * 0.6,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(context.t.shared_with, style: context.textTheme.titleMedium),
              ),
            ),
            MatchModeToggle(
              mode: exclude ? SearchMatchMode.exclude : SearchMatchMode.include,
              onChanged: (mode) => setState(() => exclude = mode == SearchMatchMode.exclude),
            ),
            ListTile(
              leading: const Icon(Icons.person_outline),
              title: Text(context.t.me),
              trailing: widget.selectedMe ? Icon(Icons.check, color: context.colorScheme.primary) : null,
              onTap: () => Navigator.of(context).pop(_SharedWithSelection.me(exclude: exclude)),
            ),
            Expanded(
              child: usersAsync.maybeWhen(
                data: (users) {
                  if (users.isEmpty) {
                    return Center(child: Text(context.t.album_share_no_users));
                  }

                  return ListView.builder(
                    itemCount: users.length,
                    itemBuilder: (context, index) {
                      final user = users[index];
                      return ListTile(
                        leading: UserCircleAvatar(user: user),
                        title: Text(user.name),
                        subtitle: Text(user.email),
                        trailing: widget.selectedUserId == user.id
                            ? Icon(Icons.check, color: context.colorScheme.primary)
                            : null,
                        onTap: () => Navigator.of(context).pop(_SharedWithSelection.person(user, exclude: exclude)),
                      );
                    },
                  );
                },
                orElse: () => const Center(child: CircularProgressIndicator()),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _IAmRoleSelection {
  const _IAmRoleSelection({required this.mode, required this.exclude});

  final QuickFilterMode mode;
  final bool exclude;
}

class _AlbumIAmRolePicker extends StatefulWidget {
  const _AlbumIAmRolePicker({required this.currentMode, required this.exclude});

  final QuickFilterMode currentMode;
  final bool exclude;

  @override
  State<_AlbumIAmRolePicker> createState() => _AlbumIAmRolePickerState();
}

class _AlbumIAmRolePickerState extends State<_AlbumIAmRolePicker> {
  late bool exclude = widget.exclude;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(context.t.album_filter_i_am, style: context.textTheme.titleMedium),
            ),
          ),
          MatchModeToggle(
            mode: exclude ? SearchMatchMode.exclude : SearchMatchMode.include,
            onChanged: (mode) => setState(() => exclude = mode == SearchMatchMode.exclude),
          ),
          _IAmRoleTile(
            label: context.t.owner,
            mode: QuickFilterMode.myAlbums,
            currentMode: widget.currentMode,
            exclude: exclude,
          ),
          _IAmRoleTile(
            label: context.t.role_editor,
            mode: QuickFilterMode.editor,
            currentMode: widget.currentMode,
            exclude: exclude,
          ),
          _IAmRoleTile(
            label: context.t.role_viewer,
            mode: QuickFilterMode.viewer,
            currentMode: widget.currentMode,
            exclude: exclude,
          ),
        ],
      ),
    );
  }
}

class _IAmRoleTile extends StatelessWidget {
  const _IAmRoleTile({
    required this.label,
    required this.mode,
    required this.currentMode,
    required this.exclude,
  });

  final String label;
  final QuickFilterMode mode;
  final QuickFilterMode currentMode;
  final bool exclude;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      title: Text(label),
      trailing: currentMode == mode ? Icon(Icons.check, color: context.colorScheme.primary) : null,
      onTap: () => Navigator.of(context).pop(_IAmRoleSelection(mode: mode, exclude: exclude)),
    );
  }
}

class _QuickFilterButton extends StatelessWidget {
  const _QuickFilterButton({required this.isSelected, required this.onTap, required this.label, this.showMenu = false});

  final bool isSelected;
  final VoidCallback onTap;
  final String label;
  final bool showMenu;

  @override
  Widget build(BuildContext context) {
    final color = isSelected ? context.colorScheme.onPrimary : context.colorScheme.onSurface;
    return TextButton(
      onPressed: onTap,
      style: ButtonStyle(
        backgroundColor: WidgetStateProperty.all(isSelected ? context.colorScheme.primary : Colors.transparent),
        shape: WidgetStateProperty.all(
          RoundedRectangleBorder(
            borderRadius: const BorderRadius.all(Radius.circular(20)),
            side: BorderSide(color: context.colorScheme.onSurface.withAlpha(25), width: 1),
          ),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(label, style: TextStyle(color: color, fontSize: 14)),
          if (showMenu) Icon(Icons.arrow_drop_down, size: 18, color: color),
        ],
      ),
    );
  }
}

class _QuickSortAndViewMode extends StatelessWidget {
  const _QuickSortAndViewMode({
    required this.isGrid,
    required this.onToggleViewMode,
    required this.onSortChanged,
    required this.currentSortMode,
    required this.currentIsReverse,
    this.controller,
  });

  final bool isGrid;
  final VoidCallback onToggleViewMode;
  final MenuController? controller;
  final Future<void> Function(AlbumSort) onSortChanged;
  final AlbumSortMode currentSortMode;
  final bool currentIsReverse;

  @override
  Widget build(BuildContext context) {
    return SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      sliver: SliverToBoxAdapter(
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            _SortButton(
              onSortChanged,
              controller: controller,
              initialSortMode: currentSortMode,
              initialIsReverse: currentIsReverse,
            ),
            IconButton(
              icon: Icon(
                isGrid ? Icons.view_list_outlined : Icons.grid_view_outlined,
                size: 24,
                color: context.colorScheme.onSurface,
              ),
              onPressed: onToggleViewMode,
            ),
          ],
        ),
      ),
    );
  }
}

class _AlbumList extends ConsumerWidget {
  const _AlbumList({required this.albums, required this.userId, required this.onAlbumSelected});

  final List<RemoteAlbum> albums;
  final String? userId;
  final AlbumSelectorCallback onAlbumSelected;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (albums.isEmpty) {
      return SliverToBoxAdapter(
        child: Center(
          child: Padding(padding: const EdgeInsets.all(20.0), child: Text(context.t.album_search_not_found)),
        ),
      );
    }

    return SliverPadding(
      padding: const EdgeInsets.only(left: 16.0, right: 16, bottom: 64),
      sliver: SliverList.builder(
        itemBuilder: (_, index) {
          final album = albums[index];
          final isOwner = album.ownerId == userId;

          if (isOwner) {
            return Padding(
              padding: const EdgeInsets.only(bottom: 8.0),
              child: Dismissible(
                key: ValueKey(album.id),
                background: Container(
                  color: context.colorScheme.error,
                  alignment: Alignment.centerRight,
                  padding: const EdgeInsets.only(right: 16),
                  child: Icon(Icons.delete, color: context.colorScheme.onError),
                ),
                direction: DismissDirection.endToStart,
                confirmDismiss: (direction) {
                  return showDialog<bool>(
                    context: context,
                    builder: (context) => ConfirmDialog(
                      onOk: () => true,
                      title: context.t.delete_album,
                      content: context.t.album_delete_confirmation(
                        album: ref.read(companionAlbumIndexProvider).displayName(album),
                      ),
                      ok: context.t.delete,
                    ),
                  );
                },
                onDismissed: (direction) async {
                  await ref.read(remoteAlbumProvider.notifier).deleteAlbum(album.id);
                },
                child: AlbumTile(
                  album: album,
                  isOwner: isOwner,
                  displayName: ref.watch(companionAlbumIndexProvider).displayName(album),
                  onAlbumSelected: onAlbumSelected,
                ),
              ),
            );
          } else {
            return Padding(
              padding: const EdgeInsets.only(bottom: 8.0),
              child: AlbumTile(
                album: album,
                isOwner: isOwner,
                displayName: ref.watch(companionAlbumIndexProvider).displayName(album),
                onAlbumSelected: onAlbumSelected,
              ),
            );
          }
        },
        itemCount: albums.length,
      ),
    );
  }
}

class _AlbumGrid extends StatelessWidget {
  const _AlbumGrid({required this.albums, required this.userId, required this.onAlbumSelected});

  final List<RemoteAlbum> albums;
  final String? userId;
  final AlbumSelectorCallback onAlbumSelected;

  @override
  Widget build(BuildContext context) {
    if (albums.isEmpty) {
      return SliverToBoxAdapter(
        child: Center(
          child: Padding(padding: const EdgeInsets.all(20.0), child: Text(context.t.album_search_not_found)),
        ),
      );
    }

    return SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: 16.0),
      sliver: SliverGrid(
        gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
          maxCrossAxisExtent: 250,
          mainAxisSpacing: 4,
          crossAxisSpacing: 4,
          childAspectRatio: .62,
        ),
        delegate: SliverChildBuilderDelegate((context, index) {
          final album = albums[index];
          return _GridAlbumCard(album: album, userId: userId, onAlbumSelected: onAlbumSelected);
        }, childCount: albums.length),
      ),
    );
  }
}

class _GridAlbumCard extends ConsumerWidget {
  const _GridAlbumCard({required this.album, required this.userId, required this.onAlbumSelected});

  final RemoteAlbum album;
  final String? userId;
  final AlbumSelectorCallback onAlbumSelected;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final albumThumbnailAsset = ref.watch(assetServiceProvider).getRemoteAsset(album.thumbnailAssetId ?? "");
    final albums = ref.watch(remoteAlbumProvider.select((state) => state.albums));
    final companionIndex = ref.watch(companionAlbumIndexProvider);
    final subalbumCount = companionIndex.hideCompanions(SubalbumName.directChildren(album, albums)).length;

    return GestureDetector(
      onTap: () => onAlbumSelected(album),
      child: Card(
        elevation: 0,
        color: context.colorScheme.surfaceBright,
        shape: RoundedRectangleBorder(
          borderRadius: const BorderRadius.all(Radius.circular(16)),
          side: BorderSide(color: context.colorScheme.onSurface.withAlpha(25), width: 1),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              flex: 2,
              child: ClipRRect(
                borderRadius: const BorderRadius.vertical(top: Radius.circular(15)),
                child: SizedBox(
                  width: double.infinity,
                  child: FutureBuilder(
                    future: albumThumbnailAsset,
                    builder: (context, snapshot) {
                      if (snapshot.hasData && snapshot.data != null) {
                        return Thumbnail.remote(
                          remoteId: album.thumbnailAssetId!,
                          thumbhash: snapshot.data!.thumbHash ?? "",
                        );
                      }

                      return ColoredBox(
                        color: context.colorScheme.surfaceContainerHighest,
                        child: const Icon(Icons.photo_album_rounded, size: 40, color: Colors.grey),
                      );
                    },
                  ),
                ),
              ),
            ),
            Expanded(
              flex: 1,
              child: Padding(
                padding: const EdgeInsets.all(12.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    Row(
                      children: [
                        if (ref.watch(albumHasSyncProvider(album.id))) ...[
                          Icon(Icons.sync, size: 14, color: context.colorScheme.primary),
                          const SizedBox(width: 4),
                        ],
                        if (ref.watch(autoAlbumProvider.select((records) => records.containsKey(album.id))) ||
                            ref.watch(albumHasAutoProvider(album.id))) ...[
                          Icon(Icons.auto_fix_high, size: 14, color: context.colorScheme.primary),
                          const SizedBox(width: 4),
                        ],
                        Expanded(
                          child: Text(
                            ref.watch(companionAlbumIndexProvider).displayName(album),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: context.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
                          ),
                        ),
                      ],
                    ),
                    Text(
                      SubalbumName.listSubtitle(
                        itemsLabel: context.t.items_count(count: album.assetCount),
                        subalbumCount: subalbumCount,
                        subalbumsLabel: context.t.subalbums_count(count: subalbumCount),
                        ownershipLabel: album.ownerId != userId
                            ? context.t.shared_by_user(user: album.ownerName)
                            : context.t.owned,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.textTheme.labelMedium?.copyWith(color: context.colorScheme.onSurfaceSecondary),
                    ),
                    AlbumAccessAvatars(
                      albumId: album.id,
                      currentUserId: userId,
                      showRole: true,
                      size: 18,
                      maxVisible: 3,
                      onTap: () => context.pushRoute(AlbumOptionsRoute(album: album)),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class AddToAlbumHeader extends ConsumerWidget {
  const AddToAlbumHeader({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    Future<void> onCreateAlbum() async {
      final albumName = await showDialog<String?>(context: context, builder: (context) => const NewAlbumNameModal());
      if (albumName == null || !context.mounted) {
        return;
      }

      final selectedAssets = ref.read(multiSelectProvider).selectedAssets;
      final newAlbum = await ref
          .read(remoteAlbumProvider.notifier)
          .createAlbumWithAssets(title: albumName, assets: selectedAssets);

      if (!context.mounted) {
        return;
      }

      if (newAlbum == null) {
        ImmichToast.show(context: context, toastType: ToastType.error, msg: context.t.errors.failed_to_create_album);
        return;
      }

      ref.read(multiSelectProvider.notifier).reset();
      unawaited(context.pushRoute(RemoteAlbumRoute(album: newAlbum)));
    }

    return SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      sliver: SliverToBoxAdapter(
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(context.t.add_to_album, style: context.textTheme.titleSmall),
            TextButton.icon(
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4), // remove internal padding
                minimumSize: Size.zero, // allow shrinking
                tapTargetSize: MaterialTapTargetSize.shrinkWrap, // remove extra height
              ),
              onPressed: onCreateAlbum,
              icon: Icon(Icons.add, color: context.primaryColor),
              label: Text(
                context.t.common_create_new_album,
                style: TextStyle(color: context.primaryColor, fontWeight: FontWeight.bold, fontSize: 14),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class CreateAlbumButton extends ConsumerWidget {
  const CreateAlbumButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    Future<void> onCreateAlbum() async {
      final albumName = await showDialog<String?>(context: context, builder: (context) => const NewAlbumNameModal());
      if (albumName == null || !context.mounted) {
        return;
      }

      final asset = ref.read(assetViewerProvider).currentAsset;

      if (asset == null) {
        ImmichToast.show(context: context, msg: "Cannot load asset information.", toastType: ToastType.error);
        return;
      }

      final album = await ref
          .read(remoteAlbumProvider.notifier)
          .createAlbum(title: albumName, assetIds: [asset.remoteId!]);

      if (!context.mounted) {
        return;
      }

      if (album == null) {
        ImmichToast.show(context: context, toastType: ToastType.error, msg: context.t.errors.failed_to_create_album);
        return;
      }

      ImmichToast.show(
        context: context,
        msg: context.t.add_to_album_bottom_sheet_added(album: album.name),
      );

      // Invalidate using the asset's remote ID to refresh the "Appears in" list
      ref.invalidate(albumsContainingAssetProvider(asset.remoteId!));
      ref.invalidate(assetShareOverlayProvider(asset.remoteId!));

      ContextHelper(context).pop();
    }

    return SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      sliver: SliverToBoxAdapter(
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(context.t.add_to_album, style: context.textTheme.titleSmall),
            TextButton.icon(
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              onPressed: onCreateAlbum,
              icon: Icon(Icons.add, color: context.primaryColor),
              label: Text(
                context.t.common_create_new_album,
                style: TextStyle(color: context.primaryColor, fontWeight: FontWeight.bold, fontSize: 14),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
