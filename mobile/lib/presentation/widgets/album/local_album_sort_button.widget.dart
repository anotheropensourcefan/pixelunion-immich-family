import 'package:flutter/material.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:immich_mobile/constants/enums.dart';
import 'package:immich_mobile/domain/models/album/local_album_sort.dart';
import 'package:immich_mobile/extensions/build_context_extensions.dart';
import 'package:immich_mobile/generated/translations.g.dart';
import 'package:immich_mobile/providers/infrastructure/album.provider.dart';
import 'package:immich_mobile/providers/infrastructure/settings.provider.dart';

class LocalAlbumSortButton extends ConsumerWidget {
  const LocalAlbumSortButton({super.key});

  Future<void> _onMenuTapped(WidgetRef ref, LocalAlbumSort current, LocalAlbumSortMode sortMode) async {
    final selected = current.mode == sortMode;
    final next = LocalAlbumSort(mode: sortMode, isReverse: selected ? !current.isReverse : false);
    final settings = ref.read(settingsProvider);
    await settings.write(.localAlbumSortMode, next.mode);
    await settings.write(.localAlbumIsReverse, next.isReverse);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sort = ref.watch(localAlbumSortProvider);
    final effectiveOrder = sort.mode.effectiveOrder(sort.isReverse);

    return MenuAnchor(
      style: MenuStyle(
        elevation: const WidgetStatePropertyAll(1),
        shape: WidgetStateProperty.all(
          const RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(24))),
        ),
        padding: const WidgetStatePropertyAll(EdgeInsets.all(4)),
      ),
      consumeOutsideTap: true,
      menuChildren: LocalAlbumSortMode.values
          .map(
            (sortMode) => MenuItemButton(
              leadingIcon: sort.mode == sortMode
                  ? Icon(
                      effectiveOrder == SortOrder.desc ? Icons.keyboard_arrow_down : Icons.keyboard_arrow_up_rounded,
                      color: context.colorScheme.onPrimary,
                    )
                  : const Icon(Icons.abc, color: Colors.transparent),
              onPressed: () => _onMenuTapped(ref, sort, sortMode),
              style: ButtonStyle(
                padding: WidgetStateProperty.all(const EdgeInsets.fromLTRB(12, 12, 24, 12)),
                backgroundColor: WidgetStateProperty.all(
                  sort.mode == sortMode ? context.colorScheme.primary : Colors.transparent,
                ),
                shape: WidgetStateProperty.all(
                  const RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(12))),
                ),
              ),
              child: Text(
                sortMode.label(context.t),
                style: context.textTheme.labelLarge?.copyWith(
                  color: sort.mode == sortMode
                      ? context.colorScheme.onPrimary
                      : context.colorScheme.onSurface.withAlpha(185),
                ),
              ),
            ),
          )
          .toList(),
      builder: (context, controller, child) {
        return Tooltip(
          message: context.t.sort_by,
          child: GestureDetector(
            onTap: () {
              if (controller.isOpen) {
                controller.close();
              } else {
                controller.open();
              }
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(right: 5),
                    child: effectiveOrder == SortOrder.desc
                        ? Icon(Icons.keyboard_arrow_down, color: context.colorScheme.onSurface)
                        : Icon(Icons.keyboard_arrow_up_rounded, color: context.colorScheme.onSurface),
                  ),
                  Text(
                    sort.mode.label(context.t),
                    style: context.textTheme.labelLarge?.copyWith(color: context.colorScheme.onSurface.withAlpha(225)),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
