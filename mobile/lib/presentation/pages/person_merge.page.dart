import 'dart:async';

import 'package:auto_route/auto_route.dart';
import 'package:flutter/material.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:immich_mobile/data/store.dart';
import 'package:immich_mobile/domain/models/person.model.dart';
import 'package:immich_mobile/extensions/asyncvalue_extensions.dart';
import 'package:immich_mobile/extensions/build_context_extensions.dart';
import 'package:immich_mobile/extensions/string_extensions.dart';
import 'package:immich_mobile/generated/translations.g.dart';
import 'package:immich_mobile/pages/common/large_leading_tile.dart';
import 'package:immich_mobile/presentation/widgets/images/remote_image_provider.dart';
import 'package:immich_mobile/providers/infrastructure/sync.provider.dart';
import 'package:immich_mobile/providers/infrastructure/toast.provider.dart';
import 'package:immich_mobile/utils/error_handler.dart';
import 'package:immich_mobile/utils/image_url_builder.dart';
import 'package:immich_mobile/widgets/common/confirm_dialog.dart';
import 'package:immich_mobile/widgets/common/search_field.dart';

const _kMergePeopleLimit = 5;

@RoutePage()
class PersonMergePage extends ConsumerStatefulWidget {
  const PersonMergePage({super.key, required this.person});

  final Person person;

  @override
  ConsumerState<PersonMergePage> createState() => _PersonMergePageState();
}

class _PersonMergePageState extends ConsumerState<PersonMergePage> {
  late Person _target;
  final List<Person> _selected = [];
  String _search = '';
  bool _merging = false;

  @override
  void initState() {
    super.initState();
    _target = widget.person;
  }

  Future<void> _onSelect(Person person) async {
    final alreadySelected = _selected.any((selected) => selected.id == person.id);
    if (alreadySelected) {
      setState(() {
        _selected.removeWhere((selected) => selected.id == person.id);
      });
      return;
    }

    if (_selected.length >= _kMergePeopleLimit) {
      await ref.read(toastServiceProvider).error(context.t.merge_people_limit);
      return;
    }

    setState(() {
      _selected.insert(0, person);
    });

    if (_selected.length == 1 && _target.name.isEmpty && person.name.isNotEmpty) {
      _swapWithFirstSelected();
    }
  }

  void _swapWithFirstSelected() {
    if (_selected.isEmpty) {
      return;
    }

    setState(() {
      final previousTarget = _target;
      _target = _selected.first;
      _selected[0] = previousTarget;
    });
  }

  Future<void> _merge() async {
    if (_selected.isEmpty || _merging) {
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) =>
          ConfirmDialog(title: context.t.merge_people, content: context.t.merge_people_prompt, ok: context.t.merge),
    );
    if (confirmed != true || !mounted) {
      return;
    }

    setState(() => _merging = true);
    try {
      final merged = await ref
          .read(Store.people)
          .merge(targetId: _target.id, sourceIds: _selected.map((person) => person.id).toList());
      unawaited(ref.read(syncStreamServiceProvider).sync());
      if (!mounted) {
        return;
      }
      ref.read(toastServiceProvider).success(context.t.merged_people_count(count: _selected.length));
      await context.maybePop(merged);
    } catch (error, stack) {
      handleError(error, stack: stack, description: 'Failed to merge people');
    } finally {
      if (mounted) {
        setState(() => _merging = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final people = ref.watch(Store.people.all());
    final hiddenIds = {_target.id, ..._selected.map((person) => person.id)};

    return Scaffold(
      appBar: AppBar(
        title: Text(_selected.isEmpty ? context.t.merge_people : context.t.selected_count(count: _selected.length)),
        actions: [
          TextButton(
            onPressed: _selected.isEmpty || _merging ? null : _merge,
            child: _merging
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                : Text(context.t.merge),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Text(context.t.choose_matching_people_to_merge, textAlign: TextAlign.center),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (final person in _selected) ...[
                  _FaceAvatar(person: person, size: 64, onTap: () => unawaited(_onSelect(person))),
                  const SizedBox(width: 8),
                ],
                if (_selected.isNotEmpty) ...[
                  Column(
                    children: [
                      const Icon(Icons.merge, size: 32),
                      if (_selected.length == 1)
                        IconButton(
                          tooltip: context.t.swap_merge_direction,
                          onPressed: _swapWithFirstSelected,
                          icon: const Icon(Icons.swap_horiz),
                        ),
                    ],
                  ),
                  const SizedBox(width: 8),
                ],
                _FaceAvatar(person: _target, size: 88),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(8),
            child: SearchField(
              onChanged: (value) => setState(() => _search = value),
              filled: true,
              hintText: context.t.filter_people,
            ),
          ),
          Expanded(
            child: people.widgetWhen(
              onData: (people) {
                final filtered = people.where((person) {
                  if (hiddenIds.contains(person.id)) {
                    return false;
                  }
                  return person.name.toLowerCase().removeDiacritics().contains(
                    _search.toLowerCase().removeDiacritics(),
                  );
                }).toList();

                return ListView.builder(
                  itemCount: filtered.length,
                  padding: const EdgeInsets.all(8),
                  itemBuilder: (context, index) {
                    final person = filtered[index];
                    return Padding(
                      key: ValueKey(person.id),
                      padding: const EdgeInsets.only(bottom: 2),
                      child: LargeLeadingTile(
                        title: Text(
                          person.name.nullIfEmpty ?? context.t.no_name,
                          style: context.textTheme.bodyLarge?.copyWith(fontSize: 20, fontWeight: FontWeight.w500),
                        ),
                        leading: SizedBox(height: 60, child: _FaceAvatar(person: person, size: 60)),
                        onTap: () => unawaited(_onSelect(person)),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _FaceAvatar extends StatelessWidget {
  const _FaceAvatar({required this.person, required this.size, this.onTap});

  final Person person;
  final double size;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final avatar = Material(
      shape: const CircleBorder(),
      elevation: 3,
      child: CircleAvatar(
        maxRadius: size / 2,
        backgroundImage: RemoteImageProvider(url: getFaceThumbnailUrl(person.id, updatedAt: person.updatedAt)),
      ),
    );

    if (onTap == null) {
      return SizedBox(width: size, height: size, child: avatar);
    }

    return GestureDetector(
      onTap: onTap,
      child: SizedBox(width: size, height: size, child: avatar),
    );
  }
}
