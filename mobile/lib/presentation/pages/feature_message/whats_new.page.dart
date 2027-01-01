import 'package:auto_route/auto_route.dart';
import 'package:flutter/material.dart';
import 'package:immich_mobile/domain/models/family_whats_new.model.dart';
import 'package:immich_mobile/domain/models/feature_message.model.dart';
import 'package:immich_mobile/extensions/build_context_extensions.dart';
import 'package:immich_mobile/generated/translations.g.dart';
import 'package:immich_mobile/presentation/widgets/feature_message/feature_message_placeholder.widget.dart';

@RoutePage()
class WhatsNewPage extends StatelessWidget {
  const WhatsNewPage({super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          centerTitle: false,
          title: Text(context.t.whats_new),
          bottom: TabBar(
            tabs: [
              Tab(text: context.t.whats_new_tab_pixelunion),
              Tab(text: context.t.whats_new_tab_pu_family),
            ],
          ),
        ),
        body: const TabBarView(children: [_PixelUnionHighlights(), _FamilyHighlights()]),
      ),
    );
  }
}

class _PixelUnionHighlights extends StatelessWidget {
  const _PixelUnionHighlights();

  @override
  Widget build(BuildContext context) {
    final highlights = visibleFeatureMessageHighlights;
    return ListView.separated(
      key: const Key('whats-new-pixelunion-list'),
      padding: const EdgeInsets.only(top: 16, bottom: 64),
      itemCount: highlights.length,
      separatorBuilder: (_, _) => const SizedBox(height: 24),
      itemBuilder: (_, index) => _HighlightCard(highlight: highlights[index]),
    );
  }
}

class _FamilyHighlights extends StatelessWidget {
  const _FamilyHighlights();

  @override
  Widget build(BuildContext context) {
    return ListView(
      key: const Key('whats-new-family-list'),
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 64),
      children: [
        Text(
          context.t.whats_new_family_intro,
          style: context.textTheme.bodyMedium?.copyWith(color: context.colorScheme.onSurfaceVariant),
        ),
        const SizedBox(height: 24),
        for (final group in familyWhatsNewGroups) ...[
          Text(group.title(context.t), style: context.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          for (final item in group.items) _FamilyFeatureTile(item: item),
          const SizedBox(height: 16),
        ],
      ],
    );
  }
}

class _FamilyFeatureTile extends StatelessWidget {
  final FamilyWhatsNewItem item;

  const _FamilyFeatureTile({required this.item});

  @override
  Widget build(BuildContext context) {
    final scheme = context.colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: scheme.surfaceContainerHighest,
          borderRadius: const BorderRadius.all(Radius.circular(18)),
          border: Border.all(color: scheme.outlineVariant.withValues(alpha: 0.5)),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(item.icon, color: scheme.primary),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.title(context.t),
                      style: context.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      item.body(context.t),
                      style: context.textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HighlightCard extends StatelessWidget {
  final FeatureHighlight highlight;

  const _HighlightCard({required this.highlight});

  @override
  Widget build(BuildContext context) {
    final scheme = context.colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              color: scheme.surfaceContainerHighest,
              borderRadius: const BorderRadius.all(Radius.circular(18)),
              border: Border.all(color: scheme.outlineVariant.withValues(alpha: 0.5)),
            ),
            child: ClipRRect(
              borderRadius: const BorderRadius.all(Radius.circular(18)),
              child: SizedBox(
                width: double.infinity,
                height: 256,
                child: highlight.image == null
                    ? const FeatureMessagePlaceholder()
                    : Image.asset(
                        highlight.image!,
                        fit: BoxFit.contain,
                        errorBuilder: (context, _, _) => const FeatureMessagePlaceholder(),
                      ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text(highlight.title(context.t), style: context.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
          const SizedBox(height: 4),
          Text(
            highlight.body(context.t),
            style: context.textTheme.bodyMedium?.copyWith(color: context.colorScheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}
