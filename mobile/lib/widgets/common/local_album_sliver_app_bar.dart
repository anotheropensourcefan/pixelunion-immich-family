import 'package:auto_route/auto_route.dart';
import 'package:flutter/material.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:immich_mobile/extensions/build_context_extensions.dart';
import 'package:immich_mobile/generated/translations.g.dart';
import 'package:immich_mobile/providers/infrastructure/readonly_mode.provider.dart';
import 'package:immich_mobile/routing/router.dart';

class LocalAlbumsSliverAppBar extends ConsumerWidget {
  const LocalAlbumsSliverAppBar({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final readonly = ref.watch(readonlyModeProvider);

    return SliverAppBar(
      floating: true,
      pinned: true,
      snap: false,
      backgroundColor: context.colorScheme.surfaceContainer,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(5))),
      automaticallyImplyLeading: true,
      centerTitle: true,
      title: Text(context.t.on_this_device),
      actions: [
        if (!readonly)
          IconButton(
            tooltip: context.t.folder_album_title,
            icon: const Icon(Icons.create_new_folder_outlined),
            onPressed: () => context.pushRoute(FolderAlbumRoute()),
          ),
      ],
    );
  }
}
