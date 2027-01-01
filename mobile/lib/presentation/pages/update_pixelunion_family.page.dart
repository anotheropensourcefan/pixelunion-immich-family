import 'dart:async';

import 'package:auto_route/auto_route.dart';
import 'package:flutter/material.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:immich_mobile/constants/constants.dart';
import 'package:immich_mobile/domain/models/pixelunion_family_release.model.dart';
import 'package:immich_mobile/extensions/build_context_extensions.dart';
import 'package:immich_mobile/extensions/datetime_extensions.dart';
import 'package:immich_mobile/generated/translations.g.dart';
import 'package:immich_mobile/providers/pixelunion_family_release.provider.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

@RoutePage()
class UpdatePixelUnionFamilyPage extends ConsumerWidget {
  const UpdatePixelUnionFamilyPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final release = ref.watch(pixelUnionFamilyLatestReleaseProvider);

    return Scaffold(
      appBar: AppBar(centerTitle: false, title: Text(context.t.update_pixelunion_family)),
      body: release.when(
        loading: () => Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const CircularProgressIndicator(),
              const SizedBox(height: 16),
              Text(context.t.update_pixelunion_family_searching),
            ],
          ),
        ),
        error: (_, _) => _StatusMessage(
          icon: Icons.error_outline,
          title: context.t.update_pixelunion_family_error,
          actionLabel: context.t.retry,
          onAction: () => ref.invalidate(pixelUnionFamilyLatestReleaseProvider),
        ),
        data: (value) {
          if (value == null) {
            return _StatusMessage(
              icon: Icons.system_update_alt_outlined,
              title: context.t.update_pixelunion_family_empty,
              detail: context.t.update_pixelunion_family_empty_detail,
              actionLabel: context.t.retry,
              onAction: () => ref.invalidate(pixelUnionFamilyLatestReleaseProvider),
            );
          }
          return _ReleaseDetails(release: value);
        },
      ),
    );
  }
}

class _ReleaseDetails extends StatelessWidget {
  const _ReleaseDetails({required this.release});

  final PixelUnionFamilyRelease release;

  Future<void> _openReleasePage() {
    final url = release.htmlUrl.isEmpty ? kPixelUnionFamilyReleasesPage : release.htmlUrl;
    return launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    final notes = release.body.trim();
    final publishedAt = release.publishedAt;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 64),
      children: [
        Text(release.title, style: context.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w600)),
        if (release.tagName.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(
            context.t.whats_new_version(version: release.tagName),
            style: context.textTheme.bodyMedium?.copyWith(color: context.colorScheme.onSurfaceVariant),
          ),
        ],
        if (publishedAt != null) ...[
          const SizedBox(height: 4),
          Text(
            context.t.update_pixelunion_family_published(
              date: DateFormat.yMMMd(resolvedDateTimeLocale()).format(publishedAt.toLocal()),
            ),
            style: context.textTheme.bodyMedium?.copyWith(color: context.colorScheme.onSurfaceVariant),
          ),
        ],
        const SizedBox(height: 20),
        Text(context.t.update_pixelunion_family_notes, style: context.textTheme.titleMedium),
        const SizedBox(height: 8),
        DecoratedBox(
          decoration: BoxDecoration(
            color: context.colorScheme.surfaceContainer,
            borderRadius: const BorderRadius.all(Radius.circular(16)),
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: SelectableText(
              notes.isEmpty ? context.t.update_pixelunion_family_no_notes : notes,
              style: context.textTheme.bodyMedium,
            ),
          ),
        ),
        const SizedBox(height: 16),
        Text(
          context.t.update_pixelunion_family_download_hint,
          style: context.textTheme.bodyMedium?.copyWith(color: context.colorScheme.onSurfaceVariant),
        ),
        const SizedBox(height: 16),
        FilledButton.icon(
          onPressed: () => unawaited(_openReleasePage()),
          icon: const Icon(Icons.download_outlined),
          label: Text(context.t.download),
        ),
      ],
    );
  }
}

class _StatusMessage extends StatelessWidget {
  const _StatusMessage({
    required this.icon,
    required this.title,
    this.detail,
    required this.actionLabel,
    required this.onAction,
  });

  final IconData icon;
  final String title;
  final String? detail;
  final String actionLabel;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 48, color: context.primaryColor),
            const SizedBox(height: 16),
            Text(title, textAlign: TextAlign.center, style: context.textTheme.titleMedium),
            if (detail != null) ...[
              const SizedBox(height: 8),
              Text(
                detail!,
                textAlign: TextAlign.center,
                style: context.textTheme.bodyMedium?.copyWith(color: context.colorScheme.onSurfaceVariant),
              ),
            ],
            const SizedBox(height: 16),
            TextButton(onPressed: onAction, child: Text(actionLabel)),
          ],
        ),
      ),
    );
  }
}
