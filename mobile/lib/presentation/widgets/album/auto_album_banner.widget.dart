import 'dart:async';

import 'package:auto_route/auto_route.dart';
import 'package:flutter/material.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:immich_mobile/domain/models/album/album.model.dart';
import 'package:immich_mobile/extensions/build_context_extensions.dart';
import 'package:immich_mobile/generated/translations.g.dart';
import 'package:immich_mobile/presentation/pages/search/paginated_search.provider.dart';
import 'package:immich_mobile/providers/infrastructure/auto_album.provider.dart';
import 'package:immich_mobile/routing/router.dart';
import 'package:immich_mobile/utils/auto_album_filter_summary.dart';

class AutoAlbumBanner extends ConsumerWidget {
  const AutoAlbumBanner({super.key, required this.album});

  final RemoteAlbum album;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final record = ref.watch(autoAlbumProvider.select((records) => records[album.id]));
    if (record == null) {
      return const SizedBox.shrink();
    }

    final labels = searchFilterSummary(record.filter, context);

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: context.colorScheme.secondaryContainer.withValues(alpha: 0.5),
          borderRadius: const BorderRadius.all(Radius.circular(16)),
        ),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.auto_fix_high, size: 18, color: context.colorScheme.primary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      context.t.auto_album_saved_filters,
                      style: context.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
                    ),
                  ),
                  TextButton(
                    onPressed: () {
                      ref.read(paginatedSearchProvider.notifier).clear();
                      ref.read(searchPreFilterProvider.notifier)
                        ..clear()
                        ..setFilter(record.filter);
                      ref.read(autoAlbumEditProvider.notifier).start(album.id);
                      unawaited(context.navigateTo(const SearchRoute()));
                    },
                    child: Text(context.t.auto_album_change_filters),
                  ),
                ],
              ),
              if (labels.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(labels.join(' • '), style: context.textTheme.bodyMedium),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
