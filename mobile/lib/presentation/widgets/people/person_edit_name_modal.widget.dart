import 'dart:async';

import 'package:flutter/material.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:immich_mobile/data/store.dart';
import 'package:immich_mobile/domain/models/person.model.dart';
import 'package:immich_mobile/domain/people/person_name_match.dart';
import 'package:immich_mobile/extensions/build_context_extensions.dart';
import 'package:immich_mobile/generated/translations.g.dart';
import 'package:immich_mobile/presentation/widgets/people/person_name_edit_outcome.dart';
import 'package:immich_mobile/presentation/widgets/people/person_name_merge_dialog.widget.dart';
import 'package:immich_mobile/providers/infrastructure/readonly_mode.provider.dart';
import 'package:immich_mobile/providers/infrastructure/sync.provider.dart';
import 'package:immich_mobile/providers/infrastructure/toast.provider.dart';
import 'package:immich_mobile/utils/debug_print.dart';
import 'package:immich_mobile/utils/error_handler.dart';
import 'package:immich_mobile/widgets/common/immich_toast.dart';

class PersonNameEditForm extends ConsumerStatefulWidget {
  final Person person;

  const PersonNameEditForm({super.key, required this.person});

  @override
  ConsumerState<PersonNameEditForm> createState() => _PersonNameEditFormState();
}

class _PersonNameEditFormState extends ConsumerState<PersonNameEditForm> {
  late TextEditingController _formController;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _formController = TextEditingController(text: widget.person.name);
  }

  @override
  void dispose() {
    _formController.dispose();
    super.dispose();
  }

  Future<void> onEdit() async {
    if (_saving) {
      return;
    }

    final newName = _formController.text.trim();
    setState(() => _saving = true);

    try {
      final readonly = ref.read(readonlyModeProvider);
      if (!readonly) {
        final named = await ref.read(Store.people).visibleNamed();
        final matches = findPeopleWithSameName(people: named, name: newName, excludeId: widget.person.id);
        if (matches.isNotEmpty && mounted) {
          final decision = await showDialog<PersonNameMergeDialogResult>(
            context: context,
            builder: (_) => PersonNameMergeDialog(name: newName, matches: matches),
          );
          if (!mounted) {
            return;
          }
          if (decision == null) {
            return;
          }
          if (decision.choice == PersonNameMergeChoice.merge && decision.target != null) {
            await _mergeInto(decision.target!);
            return;
          }
        }
      }

      final result = await ref.read(Store.people).updateName(widget.person.id, newName);
      if (result != 0 && mounted) {
        context.pop<PersonNameEditOutcome>(PersonNameEditOutcome.saved(newName));
      }
    } catch (error) {
      dPrint(() => 'Error updating name: $error');

      if (!mounted) {
        return;
      }

      ImmichToast.show(
        context: context,
        msg: context.t.scaffold_body_error_occurred,
        gravity: ToastGravity.BOTTOM,
        toastType: ToastType.error,
      );
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  Future<void> _mergeInto(Person target) async {
    final Person merged;
    try {
      merged = await ref.read(Store.people).merge(targetId: target.id, sourceIds: [widget.person.id]);
    } catch (error, stack) {
      handleError(error, stack: stack, description: 'Failed to merge people');
      return;
    }

    unawaited(ref.read(syncStreamServiceProvider).sync());
    if (!mounted) {
      return;
    }
    ref.read(toastServiceProvider).success(context.t.merged_people_count(count: 1));
    context.pop<PersonNameEditOutcome>(PersonNameEditOutcome.merged(merged));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(context.t.edit_name, style: const TextStyle(fontWeight: FontWeight.bold)),
      content: SingleChildScrollView(
        child: TextFormField(
          controller: _formController,
          textCapitalization: TextCapitalization.words,
          autofocus: true,
          enabled: !_saving,
          decoration: InputDecoration(hintText: context.t.name, border: const OutlineInputBorder()),
          onFieldSubmitted: (_) => unawaited(onEdit()),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => context.pop(null),
          child: Text(
            context.t.cancel,
            style: TextStyle(color: Colors.red[300], fontWeight: FontWeight.bold),
          ),
        ),
        TextButton(
          onPressed: _saving ? null : () => unawaited(onEdit()),
          child: _saving
              ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
              : Text(
                  context.t.save,
                  style: TextStyle(color: context.primaryColor, fontWeight: FontWeight.bold),
                ),
        ),
      ],
    );
  }
}
