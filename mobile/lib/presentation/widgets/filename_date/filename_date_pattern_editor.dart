import 'package:flutter/material.dart';
import 'package:immich_mobile/domain/filename_date/filename_date_tokens.dart';
import 'package:immich_mobile/generated/translations.g.dart';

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

  void _insert(String token) {
    final selection = _controller.selection;
    final inserted = insertFilenameDateTokenAt(
      text: _controller.text,
      start: selection.start,
      end: selection.end,
      token: token,
    );
    _controller.value = TextEditingValue(
      text: inserted.text,
      selection: TextSelection.collapsed(offset: inserted.cursor),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(context.t.filename_date_repair_edit_regex),
      content: SizedBox(
        width: 420,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: _controller,
              maxLines: 3,
              autofocus: true,
              decoration: InputDecoration(hintText: context.t.filename_date_repair_regex_hint),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _TokenButton(
                  label: 'YY',
                  tooltip: context.t.filename_date_repair_insert_yy,
                  onPressed: () => _insert('YY'),
                ),
                _TokenButton(
                  label: 'YYYY',
                  tooltip: context.t.filename_date_repair_insert_yyyy,
                  onPressed: () => _insert('YYYY'),
                ),
                _TokenButton(
                  label: 'DD',
                  tooltip: context.t.filename_date_repair_insert_dd,
                  onPressed: () => _insert('DD'),
                ),
                _TokenButton(
                  label: 'MM',
                  tooltip: context.t.filename_date_repair_insert_month,
                  onPressed: () => _insert('MM'),
                ),
                _TokenButton(
                  label: 'HH',
                  tooltip: context.t.filename_date_repair_insert_hh,
                  onPressed: () => _insert('HH'),
                ),
                _TokenButton(
                  label: 'MM',
                  tooltip: context.t.filename_date_repair_insert_minute,
                  onPressed: () => _insert('MM'),
                ),
              ],
            ),
          ],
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
      child: OutlinedButton(onPressed: onPressed, child: Text(label)),
    );
  }
}
