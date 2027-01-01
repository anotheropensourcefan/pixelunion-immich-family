import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:immich_mobile/domain/filename_date/filename_date_description.dart';
import 'package:immich_mobile/generated/translations.g.dart';
import 'package:immich_mobile/providers/infrastructure/filename_date_repair.provider.dart';
import 'package:immich_mobile/providers/infrastructure/settings.provider.dart';
import 'package:immich_ui/immich_ui.dart';

class FilenameDateSettings extends HookConsumerWidget {
  const FilenameDateSettings({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final saved = ref.watch(appConfigProvider.select((config) => config.filenameDate.descriptionPattern));
    final controller = useTextEditingController(
      text: saved.isEmpty ? defaultFilenameDateDescriptionPattern : saved,
    );

    return SettingsSubPageScaffold(
      settings: [
        SettingGroupTitle(
          title: context.t.filename_date_repair_settings_title,
          subtitle: context.t.filename_date_repair_settings_subtitle,
          icon: Icons.edit_calendar_outlined,
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          child: TextField(
            controller: controller,
            decoration: InputDecoration(
              labelText: context.t.filename_date_repair_description_pattern_title,
              helperText: context.t.filename_date_repair_description_pattern_hint,
            ),
            onSubmitted: (value) {
              unawaited(() async {
                await ref.read(settingsProvider).write(.filenameDateDescriptionPattern, value.trim());
                await ref.read(filenameDateRepairServiceProvider).saveDescriptionPattern(value);
              }());
            },
          ),
        ),
      ],
      showDivider: true,
    );
  }
}
