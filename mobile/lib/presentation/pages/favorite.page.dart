import 'package:auto_route/auto_route.dart';
import 'package:flutter/material.dart';
import 'package:immich_mobile/domain/models/timeline.model.dart';
import 'package:immich_mobile/domain/services/timeline.service.dart';
import 'package:immich_mobile/generated/translations.g.dart';
import 'package:immich_mobile/models/search/view_search_filter.dart';
import 'package:immich_mobile/presentation/widgets/bottom_sheet/favorite_bottom_sheet.widget.dart';
import 'package:immich_mobile/presentation/widgets/search/shared_filter_timeline.widget.dart';
import 'package:immich_mobile/providers/infrastructure/db.provider.dart';
import 'package:immich_mobile/providers/infrastructure/timeline.provider.dart';
import 'package:immich_mobile/providers/user.provider.dart';
import 'package:immich_mobile/utils/timeline_asset_loader.dart';
import 'package:immich_mobile/widgets/common/mesmerizing_sliver_app_bar.dart';

@RoutePage()
class FavoritePage extends StatelessWidget {
  const FavoritePage({super.key});

  @override
  Widget build(BuildContext context) {
    return SharedFilterTimeline(
      preset: favoriteViewSearchFilter(),
      origin: TimelineOrigin.favorite,
      createDefaultTimeline: (ref) {
        final user = ref.watch(currentUserProvider);
        if (user == null) {
          throw Exception('User must be logged in to access favorite');
        }
        return ref.watch(timelineFactoryProvider).favorite(user.id);
      },
      loadViewAssets: (ref) async {
        final user = ref.read(currentUserProvider);
        if (user == null) {
          return const [];
        }
        return loadTimelineQueryAssets(
          ref.read(driftProvider).timelineRepository.favorite(user.id, GroupAssetsBy.day),
        );
      },
      appBar: MesmerizingSliverAppBar(title: context.t.favorites),
      bottomSheet: const FavoriteBottomSheet(),
    );
  }
}
