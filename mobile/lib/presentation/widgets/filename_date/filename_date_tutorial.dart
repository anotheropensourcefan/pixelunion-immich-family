import 'package:flutter/material.dart';
import 'package:immich_mobile/generated/translations.g.dart';

Future<void> showFilenameDateTutorial(BuildContext context) {
  return showDialog<void>(
    context: context,
    builder: (context) => const FilenameDateTutorialDialog(),
  );
}

class FilenameDateTutorialDialog extends StatelessWidget {
  const FilenameDateTutorialDialog({super.key});

  @override
  Widget build(BuildContext context) {
    final bodyStyle = Theme.of(context).textTheme.bodyMedium;
    final codeStyle = bodyStyle?.copyWith(fontFamily: 'monospace');

    return AlertDialog(
      title: Text(context.t.filename_date_repair_tutorial_title),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(context.t.filename_date_repair_tutorial_raw_regex, style: bodyStyle),
              const SizedBox(height: 12),
              Text(context.t.filename_date_repair_tutorial_required_groups, style: bodyStyle),
              const SizedBox(height: 12),
              _TutorialPiece(
                code: r'\d',
                explanation: context.t.filename_date_repair_tutorial_digit,
                codeStyle: codeStyle,
              ),
              _TutorialPiece(
                code: '{2}',
                explanation: context.t.filename_date_repair_tutorial_repeat,
                codeStyle: codeStyle,
              ),
              _TutorialPiece(
                code: '(?<year>)  (?<month>)  (?<day>)',
                explanation: context.t.filename_date_repair_tutorial_named_groups,
                codeStyle: codeStyle,
              ),
              _TutorialPiece(
                code: '(?<hour>)  (?<minute>)  (?<second>)',
                explanation: context.t.filename_date_repair_tutorial_time_groups,
                codeStyle: codeStyle,
              ),
              _TutorialPiece(
                code: r'(?<!\d)  (?!\d)',
                explanation: context.t.filename_date_repair_tutorial_boundaries,
                codeStyle: codeStyle,
              ),
              const SizedBox(height: 4),
              Text(context.t.filename_date_repair_tutorial_example_unbounded, style: bodyStyle),
              const SizedBox(height: 8),
              Text(context.t.filename_date_repair_tutorial_example_bounded, style: bodyStyle),
            ],
          ),
        ),
      ),
      actions: [TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(context.t.close))],
    );
  }
}

class _TutorialPiece extends StatelessWidget {
  const _TutorialPiece({required this.code, required this.explanation, required this.codeStyle});

  final String code;
  final String explanation;
  final TextStyle? codeStyle;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(code, style: codeStyle),
          const SizedBox(height: 4),
          Text(explanation),
        ],
      ),
    );
  }
}
