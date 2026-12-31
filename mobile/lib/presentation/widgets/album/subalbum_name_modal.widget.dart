import 'package:flutter/material.dart';
import 'package:immich_mobile/domain/utils/subalbum_name.dart';
import 'package:immich_mobile/extensions/build_context_extensions.dart';
import 'package:immich_mobile/generated/translations.g.dart';

class SubalbumNameModal extends StatefulWidget {
  const SubalbumNameModal({super.key});

  @override
  State<SubalbumNameModal> createState() => _SubalbumNameModalState();
}

class _SubalbumNameModalState extends State<SubalbumNameModal> {
  final nameController = TextEditingController();
  String? errorText;

  @override
  void dispose() {
    nameController.dispose();
    super.dispose();
  }

  void _submit() {
    final leaf = nameController.text.trim();
    if (leaf.isEmpty) {
      setState(() => errorText = context.t.name_required);
      return;
    }
    if (!SubalbumName.isValidLeaf(leaf)) {
      setState(() => errorText = context.t.subalbum_name_contains_separator);
      return;
    }

    context.pop(leaf);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(context.t.subalbum_name, style: const TextStyle(fontWeight: FontWeight.bold)),
      content: SingleChildScrollView(
        child: TextFormField(
          controller: nameController,
          textCapitalization: TextCapitalization.words,
          autofocus: true,
          decoration: InputDecoration(
            hintText: context.t.name,
            border: const OutlineInputBorder(),
            errorText: errorText,
          ),
          onFieldSubmitted: (_) => _submit(),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => context.pop(null),
          child: Text(
            context.t.cancel,
            style: TextStyle(color: Colors.red[300], fontWeight: FontWeight.bold),
          ),
        ),
        TextButton(
          onPressed: _submit,
          child: Text(
            context.t.create_album,
            style: TextStyle(color: context.primaryColor, fontWeight: FontWeight.bold),
          ),
        ),
      ],
    );
  }
}
