import 'package:flutter/material.dart';
import 'package:immich_mobile/domain/models/person.model.dart';
import 'package:immich_mobile/extensions/build_context_extensions.dart';
import 'package:immich_mobile/generated/translations.g.dart';
import 'package:immich_mobile/presentation/widgets/people/person_circle_avatar.widget.dart';

enum PersonNameMergeChoice { merge, keepSeparate }

class PersonNameMergeDialogResult {
  const PersonNameMergeDialogResult({required this.choice, this.target});

  final PersonNameMergeChoice choice;
  final Person? target;
}

class PersonNameMergeDialog extends StatefulWidget {
  const PersonNameMergeDialog({super.key, required this.name, required this.matches});

  final String name;
  final List<Person> matches;

  @override
  State<PersonNameMergeDialog> createState() => _PersonNameMergeDialogState();
}

class _PersonNameMergeDialogState extends State<PersonNameMergeDialog> {
  late Person _target;

  @override
  void initState() {
    super.initState();
    _target = widget.matches.first;
  }

  @override
  Widget build(BuildContext context) {
    final many = widget.matches.length > 1;

    return AlertDialog(
      title: Text(context.t.person_name_exists_title),
      content: SizedBox(
        width: double.maxFinite,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              many
                  ? context.t.person_name_exists_prompt_many(count: widget.matches.length, name: widget.name)
                  : context.t.person_name_exists_prompt(name: widget.name),
            ),
            const SizedBox(height: 16),
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 240),
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: widget.matches.length,
                itemBuilder: (context, index) {
                  final person = widget.matches[index];
                  return ListTile(
                    contentPadding: EdgeInsets.zero,
                    selected: person.id == _target.id,
                    leading: PersonCircleAvatar(person: person),
                    title: Text(person.name),
                    trailing: person.id == _target.id ? const Icon(Icons.check) : null,
                    onTap: () => setState(() => _target = person),
                  );
                },
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(context.t.cancel)),
        TextButton(
          onPressed: () =>
              Navigator.of(context).pop(const PersonNameMergeDialogResult(choice: PersonNameMergeChoice.keepSeparate)),
          child: Text(context.t.person_name_keep_separate),
        ),
        TextButton(
          onPressed: () => Navigator.of(
            context,
          ).pop(PersonNameMergeDialogResult(choice: PersonNameMergeChoice.merge, target: _target)),
          child: Text(
            context.t.merge,
            style: TextStyle(color: context.colorScheme.error, fontWeight: FontWeight.bold),
          ),
        ),
      ],
    );
  }
}
