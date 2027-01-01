import 'package:auto_route/auto_route.dart';
import 'package:flutter/material.dart';
import 'package:immich_mobile/domain/models/timeline.model.dart';
import 'package:immich_mobile/domain/services/timeline.service.dart';
import 'package:immich_mobile/models/search/view_search_filter.dart';
import 'package:immich_mobile/presentation/widgets/search/shared_filter_timeline.widget.dart';
import 'package:immich_mobile/providers/infrastructure/db.provider.dart';
import 'package:immich_mobile/providers/infrastructure/timeline.provider.dart';
import 'package:immich_mobile/utils/timeline_asset_loader.dart';
import 'package:immich_mobile/widgets/common/mesmerizing_sliver_app_bar.dart';

@RoutePage()
class PlaceDetailPage extends StatelessWidget {
  final String place;

  const PlaceDetailPage({super.key, required this.place});

  @override
  Widget build(BuildContext context) {
    return SharedFilterTimeline(
      preset: placeViewSearchFilter(place),
      origin: TimelineOrigin.place,
      createDefaultTimeline: (ref) => ref.watch(timelineFactoryProvider).place(place),
      loadViewAssets: (ref) {
        return loadTimelineQueryAssets(
          ref.read(driftProvider).timelineRepository.place(place, GroupAssetsBy.day),
        );
      },
      appBar: MesmerizingSliverAppBar(title: place),
    );
  }
}
