import 'package:flutter/material.dart';
import 'package:immich_mobile/domain/filename_date/filename_date_tokens.dart';
import 'package:immich_mobile/generated/translations.g.dart';
import 'package:immich_mobile/presentation/widgets/filename_date/filename_date_tutorial.dart';

Future<String?> showFilenameDatePatternEditor(BuildContext context, {required String initial}) {
  return showDialog<String>(
    context: context,
    builder: (context) => FilenameDatePatternEditorDialog(initial: initial),
  );
}

class FilenameDatePatternEditorDialog extends StatefulWidget {
  const FilenameDatePatternEditorDialog({super.key, required this.initial});

  final String initial;

  @override
  State<FilenameDatePatternEditorDialog> createState() => _FilenameDatePatternEditorDialogState();
}

class _FilenameDatePatternEditorDialogState extends State<FilenameDatePatternEditorDialog> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initial);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _insert(FilenameDateRegexInsert insert) {
    final selection = _controller.selection;
    final inserted = insertFilenameDateTokenAt(
      text: _controller.text,
      start: selection.start,
      end: selection.end,
      token: insert.text,
      cursorBack: insert.cursorBack,
    );
    _controller.value = TextEditingValue(
      text: inserted.text,
      selection: TextSelection.collapsed(offset: inserted.cursor),
    );
  }

  String _tooltip(BuildContext context, FilenameDateRegexInsert insert) {
    return switch (insert.label) {
      r'\d' => context.t.filename_date_repair_insert_digit,
      '{2}' => context.t.filename_date_repair_insert_repeat,
      '(?<year>)' => context.t.filename_date_repair_insert_year_group,
      '(?<month>)' => context.t.filename_date_repair_insert_month_group,
      '(?<day>)' => context.t.filename_date_repair_insert_day_group,
      '(?<hour>)' => context.t.filename_date_repair_insert_hour_group,
      '(?<minute>)' => context.t.filename_date_repair_insert_minute_group,
      '(?<second>)' => context.t.filename_date_repair_insert_second_group,
      r'(?<!\d)' => context.t.filename_date_repair_insert_digit_behind,
      r'(?!\d)' => context.t.filename_date_repair_insert_digit_ahead,
      _ => insert.label,
    };
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(context.t.filename_date_repair_edit_regex),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: _controller,
                maxLines: 3,
                autofocus: true,
                style: const TextStyle(fontFamily: 'monospace'),
                decoration: InputDecoration(hintText: context.t.filename_date_repair_regex_hint),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final insert in filenameDateRegexInserts)
                    _TokenButton(
                      label: insert.label,
                      tooltip: _tooltip(context, insert),
                      onPressed: () => _insert(insert),
                    ),
                ],
              ),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  onPressed: () => showFilenameDateTutorial(context),
                  child: Text(context.t.filename_date_repair_tutorial),
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(context.t.cancel)),
        TextButton(
          onPressed: () => Navigator.of(context).pop(_controller.text.trim()),
          child: Text(context.t.confirm),
        ),
      ],
    );
  }
}

class _TokenButton extends StatelessWidget {
  const _TokenButton({required this.label, required this.tooltip, required this.onPressed});

  final String label;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          visualDensity: VisualDensity.compact,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        ),
        child: Text(label, style: const TextStyle(fontFamily: 'monospace')),
      ),
    );
  }
}
