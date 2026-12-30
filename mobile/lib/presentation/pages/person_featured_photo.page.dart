import 'package:auto_route/auto_route.dart';
import 'package:flutter/material.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:immich_mobile/domain/models/asset/base_asset.model.dart';
import 'package:immich_mobile/domain/models/person.model.dart';
import 'package:immich_mobile/generated/translations.g.dart';
import 'package:immich_mobile/presentation/widgets/images/thumbnail.widget.dart';
import 'package:immich_mobile/providers/infrastructure/timeline.provider.dart';
import 'package:immich_mobile/providers/user.provider.dart';

@RoutePage()
class PersonFeaturedPhotoPage extends ConsumerStatefulWidget {
  const PersonFeaturedPhotoPage({super.key, required this.person});

  final Person person;

  @override
  ConsumerState<PersonFeaturedPhotoPage> createState() => _PersonFeaturedPhotoPageState();
}

class _PersonFeaturedPhotoPageState extends ConsumerState<PersonFeaturedPhotoPage> {
  late final Future<List<BaseAsset>> _assetsFuture;

  @override
  void initState() {
    super.initState();
    _assetsFuture = _loadAssets();
  }

  Future<List<BaseAsset>> _loadAssets() async {
    final user = ref.read(currentUserProvider);
    if (user == null) {
      return const [];
    }

    final timelineService = ref.read(timelineFactoryProvider).person(user.id, widget.person.id);
    try {
      return await timelineService.loadAllAssets();
    } finally {
      await timelineService.dispose();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(context.t.select_featured_photo)),
      body: FutureBuilder<List<BaseAsset>>(
        future: _assetsFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }

          if (snapshot.hasError) {
            return Center(child: Text(context.t.scaffold_body_error_occurred));
          }

          final assets = snapshot.data ?? const <BaseAsset>[];
          if (assets.isEmpty) {
            return Center(child: Text(context.t.no_results));
          }

          return GridView.builder(
            padding: const EdgeInsets.all(2),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 4,
              crossAxisSpacing: 2,
              mainAxisSpacing: 2,
            ),
            itemCount: assets.length,
            itemBuilder: (context, index) {
              final asset = assets[index];
              return GestureDetector(
                onTap: () => context.maybePop(asset),
                child: Thumbnail.fromAsset(asset: asset),
              );
            },
          );
        },
      ),
    );
  }
}
