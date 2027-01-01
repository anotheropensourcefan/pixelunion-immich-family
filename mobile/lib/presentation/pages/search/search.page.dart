import 'dart:async';
import 'package:auto_route/auto_route.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_hooks/flutter_hooks.dart' hide Store;
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:immich_mobile/constants/enums.dart';
import 'package:immich_mobile/domain/models/timeline.model.dart';
import 'package:immich_mobile/domain/services/timeline.service.dart';
import 'package:immich_mobile/extensions/build_context_extensions.dart';
import 'package:immich_mobile/generated/translations.g.dart';
import 'package:immich_mobile/models/search/search_filter.model.dart';
import 'package:immich_mobile/presentation/pages/search/paginated_search.provider.dart';
import 'package:immich_mobile/presentation/widgets/bottom_sheet/general_bottom_sheet.widget.dart';
import 'package:immich_mobile/presentation/widgets/search/search_filter_bar.widget.dart';
import 'package:immich_mobile/presentation/widgets/timeline/timeline.widget.dart';
import 'package:immich_mobile/providers/infrastructure/album.provider.dart';
import 'package:immich_mobile/providers/infrastructure/auto_album.provider.dart';
import 'package:immich_mobile/providers/infrastructure/timeline.provider.dart';
import 'package:immich_mobile/providers/search/search_input_focus.provider.dart';
import 'package:immich_mobile/providers/server_info.provider.dart';
import 'package:immich_mobile/routing/router.dart';
import 'package:immich_mobile/widgets/common/feature_check.dart';
import 'package:immich_mobile/widgets/common/search_field.dart';
import 'package:immich_mobile/widgets/search/search_filter/match_mode_toggle.dart';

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
      SearchFilter.empty(language: "${context.locale.languageCode}-${context.locale.countryCode}"),
    );
    final textMatchMode = useState(SearchMatchMode.include);

    void search(SearchFilter f) {
      final next = f.syncedDisplay();
      if (next == filter.value) {
        return;
      }

      filter.value = next;
      ref.read(currentSearchFilterProvider.notifier).setFilter(next.isEmpty ? null : next);

      ref.read(paginatedSearchProvider.notifier).clear();

      if (!next.isEmpty) {
        unawaited(ref.read(paginatedSearchProvider.notifier).search(next));
      }
    }

    void loadMoreSearchResults() {
      unawaited(ref.read(paginatedSearchProvider.notifier).search(filter.value));
    }

    void applyPreFilter(SearchFilter preFilter) {
      if (!context.mounted) {
        return;
      }

      final next = preFilter.syncedDisplay();
      textSearchController.clear();
      textMatchMode.value = SearchMatchMode.include;
      if (next.context != null && next.context!.isNotEmpty) {
        selectedTextSearchType.value = TextSearchType.context;
        textSearchController.text = next.context!;
      } else if (next.filename != null && next.filename!.isNotEmpty) {
        selectedTextSearchType.value = TextSearchType.filename;
        textSearchController.text = next.filename!;
        textMatchMode.value = next.filenameMode;
      } else if (next.description != null && next.description!.isNotEmpty) {
        selectedTextSearchType.value = TextSearchType.description;
        textSearchController.text = next.description!;
        textMatchMode.value = next.descriptionMode;
      } else if (next.ocr != null && next.ocr!.isNotEmpty) {
        selectedTextSearchType.value = TextSearchType.ocr;
        textSearchController.text = next.ocr!;
      }
      if (next == filter.value) {
        ref.read(currentSearchFilterProvider.notifier).setFilter(next.isEmpty ? null : next);
        return;
      }
      search(next);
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
              child: SearchFilterBar(filter: filter.value, onChanged: search),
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
