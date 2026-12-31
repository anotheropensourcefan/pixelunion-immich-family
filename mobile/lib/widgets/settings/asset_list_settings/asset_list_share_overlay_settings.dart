import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:immich_mobile/domain/models/timeline.model.dart';
import 'package:immich_mobile/generated/translations.g.dart';
import 'package:immich_mobile/providers/app_settings.provider.dart';
import 'package:immich_mobile/providers/infrastructure/settings.provider.dart';
import 'package:immich_ui/immich_ui.dart';

class ShareOverlaySettings extends HookConsumerWidget {
  const ShareOverlaySettings({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final shareOverlay = useValueNotifier(ref.watch(appConfigProvider.select((s) => s.timeline.shareOverlay)));

    Future<void> updateAppSettings(TimelineShareOverlay value) async {
      await ref.read(settingsProvider).write(.timelineShareOverlay, value);
      ref.invalidate(appSettingsServiceProvider);
    }

    void changeShareOverlay(TimelineShareOverlay? value) {
      if (value != null) {
        shareOverlay.value = value;
        unawaited(updateAppSettings(value));
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SettingGroupTitle(
          title: context.t.theme_setting_asset_list_share_overlay_title,
          subtitle: context.t.theme_setting_asset_list_share_overlay_subtitle,
          icon: Icons.group_outlined,
        ),
        SettingsRadioListTile(
          groups: [
            SettingsRadioGroup(
              title: context.t.theme_setting_asset_list_share_overlay_people,
              value: TimelineShareOverlay.people,
            ),
            SettingsRadioGroup(
              title: context.t.theme_setting_asset_list_share_overlay_album_names,
              value: TimelineShareOverlay.albumNames,
            ),
            SettingsRadioGroup(title: context.t.hidden, value: TimelineShareOverlay.hidden),
          ],
          groupBy: shareOverlay.value,
          onRadioChanged: changeShareOverlay,
        ),
      ],
    );
  }
}
