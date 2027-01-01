import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:immich_mobile/domain/filename_date/filename_date_parser.dart';
import 'package:immich_mobile/domain/filename_date/filename_date_pattern.dart';
import 'package:immich_mobile/domain/filename_date/filename_date_review.dart';
import 'package:immich_mobile/extensions/build_context_extensions.dart';
import 'package:immich_mobile/extensions/datetime_extensions.dart';
import 'package:immich_mobile/generated/translations.g.dart';

String formatFilenameDateDisplay(BuildContext context, DateTime? value) {
  if (value == null) {
    return context.t.filename_date_repair_date_unknown;
  }

  final alwaysUse24HourFormat = MediaQuery.alwaysUse24HourFormatOf(context);
  final date = DateFormat.yMMMEd(resolvedDateTimeLocale()).format(value);
  final time = value.formatTime(alwaysUse24HourFormat: alwaysUse24HourFormat);
  return '$date  •  $time';
}

class FilenameDateFilterBar extends StatelessWidget {
  const FilenameDateFilterBar({super.key, required this.datesToFixOnly, required this.onChanged});

  final bool datesToFixOnly;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: SegmentedButton<bool>(
        segments: [
          ButtonSegment(value: true, label: Text(context.t.filename_date_repair_dates_to_fix)),
          ButtonSegment(value: false, label: Text(context.t.filename_date_repair_show_all)),
        ],
        selected: {datesToFixOnly},
        onSelectionChanged: (selection) => onChanged(selection.first),
      ),
    );
  }
}

class FilenameDateHighlightedName extends StatelessWidget {
  const FilenameDateHighlightedName({super.key, required this.filename, this.pattern, this.style});

  final String filename;
  final FilenameDatePattern? pattern;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    final span = pattern == null ? null : filenameDateMatchSpan(filename, pattern!);
    final base = style ?? context.textTheme.titleSmall;
    if (span == null) {
      return Text(filename, style: base);
    }

    return Text.rich(
      TextSpan(
        style: base,
        children: [
          TextSpan(text: filename.substring(0, span.start)),
          TextSpan(
            text: filename.substring(span.start, span.end),
            style: base?.copyWith(fontWeight: FontWeight.w700, color: context.colorScheme.primary),
          ),
          TextSpan(text: filename.substring(span.end)),
        ],
      ),
    );
  }
}

class FilenameDateLines extends StatelessWidget {
  const FilenameDateLines({
    super.key,
    required this.filename,
    required this.currentAt,
    this.proposedAt,
    this.pattern,
    this.alreadyCorrect = false,
    this.keptCurrent = false,
    this.chosenAt,
    this.currentTrailing,
    this.proposedTrailing,
    this.proposedMuted = false,
    this.currentMuted = false,
  });

  final String filename;
  final DateTime? currentAt;
  final DateTime? proposedAt;
  final FilenameDatePattern? pattern;
  final bool alreadyCorrect;
  final bool keptCurrent;
  final DateTime? chosenAt;
  final Widget? currentTrailing;
  final Widget? proposedTrailing;
  final bool proposedMuted;
  final bool currentMuted;

  @override
  Widget build(BuildContext context) {
    final differs = proposedAt != null && !alreadyCorrect && !keptCurrent;
    final currentStyle = context.textTheme.bodyMedium?.copyWith(
      decoration: differs ? TextDecoration.lineThrough : null,
      color: currentMuted ? context.colorScheme.onSurface.withValues(alpha: 0.45) : null,
    );
    final proposedStyle = context.textTheme.bodyMedium?.copyWith(
      color: proposedMuted ? context.colorScheme.onSurface.withValues(alpha: 0.45) : context.colorScheme.primary,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FilenameDateHighlightedName(filename: filename, pattern: pattern),
        const SizedBox(height: 4),
        Row(
          children: [
            Expanded(child: Text(formatFilenameDateDisplay(context, currentAt), style: currentStyle)),
            ?currentTrailing,
          ],
        ),
        if (differs) ...[
          const SizedBox(height: 2),
          Row(
            children: [
              Expanded(child: Text(formatFilenameDateDisplay(context, proposedAt), style: proposedStyle)),
              ?proposedTrailing,
            ],
          ),
        ],
        if (alreadyCorrect)
          Text(context.t.filename_date_repair_already_correct, style: context.textTheme.bodySmall)
        else if (keptCurrent)
          Text(context.t.filename_date_repair_kept_current, style: context.textTheme.bodySmall),
        if (chosenAt != null) ...[
          const SizedBox(height: 2),
          Text(formatFilenameDateDisplay(context, chosenAt), style: proposedStyle),
        ],
      ],
    );
  }
}

class FilenameDateCheckButton extends StatelessWidget {
  const FilenameDateCheckButton({super.key, required this.onPressed, required this.tooltip});

  final VoidCallback? onPressed;
  final String tooltip;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: tooltip,
      onPressed: onPressed,
      icon: Icon(Icons.check_circle, color: onPressed == null ? context.colorScheme.outline : Colors.green),
    );
  }
}
