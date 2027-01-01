import 'package:flutter/material.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:immich_mobile/constants/enums.dart';
import 'package:immich_mobile/domain/models/place_sort.dart';
import 'package:immich_mobile/domain/models/places_location_consent.dart';
import 'package:immich_mobile/extensions/build_context_extensions.dart';
import 'package:immich_mobile/generated/translations.g.dart';
import 'package:immich_mobile/presentation/widgets/places/places_location_consent_dialog.dart';
import 'package:immich_mobile/providers/infrastructure/library_sort.provider.dart';
import 'package:immich_mobile/providers/infrastructure/settings.provider.dart';
import 'package:immich_mobile/services/places_location.service.dart';
import 'package:immich_mobile/widgets/common/immich_toast.dart';

class PlaceSortButton extends ConsumerWidget {
  const PlaceSortButton({super.key, this.locationService = const PlacesLocationService()});

  final PlacesLocationService locationService;

  Future<void> _applySort(WidgetRef ref, PlaceSortMode sortMode, {required bool isReverse}) async {
    final settings = ref.read(settingsProvider);
    await settings.write(.placeSortMode, sortMode);
    await settings.write(.placeIsReverse, isReverse);
  }

  Future<bool> _ensureClosestLocation(BuildContext context, WidgetRef ref) async {
    final allTime = ref.read(placesLocationAllTimeProvider);
    final sessionOnce = ref.read(placesLocationSessionOnceProvider);
    if (!PlacesLocationConsent.canSortByClosest(allTime: allTime, sessionOnce: sessionOnce)) {
      final choice = await showPlacesLocationConsentDialog(context);
      if (choice == PlacesLocationConsentChoice.refuse) {
        return false;
      }
      if (choice == PlacesLocationConsentChoice.always) {
        await ref.read(settingsProvider).write(.placesLocationAllTime, true);
      } else {
        ref.read(placesLocationSessionOnceProvider.notifier).state = true;
      }
    }

    final location = await locationService.currentLocation();
    if (location == null) {
      if (context.mounted) {
        ImmichToast.show(context: context, msg: context.t.places_location_unavailable);
      }
      return false;
    }

    ref.read(placesCurrentLocationProvider.notifier).state = location;
    return true;
  }

  Future<void> _onMenuTapped(
    BuildContext context,
    WidgetRef ref,
    PlaceSort current,
    PlaceSortMode sortMode,
  ) async {
    if (sortMode == PlaceSortMode.closest) {
      final allowed = await _ensureClosestLocation(context, ref);
      if (!allowed) {
        return;
      }
    }

    final selected = current.mode == sortMode;
    await _applySort(ref, sortMode, isReverse: selected ? !current.isReverse : false);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sort = ref.watch(placeSortProvider);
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
      menuChildren: PlaceSortMode.values
          .map(
            (sortMode) => MenuItemButton(
              leadingIcon: sort.mode == sortMode
                  ? Icon(
                      effectiveOrder == SortOrder.desc ? Icons.keyboard_arrow_down : Icons.keyboard_arrow_up_rounded,
                      color: context.colorScheme.onPrimary,
                    )
                  : const Icon(Icons.abc, color: Colors.transparent),
              onPressed: () => _onMenuTapped(context, ref, sort, sortMode),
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
