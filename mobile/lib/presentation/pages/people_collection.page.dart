import 'dart:async';

import 'package:auto_route/auto_route.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:immich_mobile/data/store.dart';
import 'package:immich_mobile/domain/models/people_sort.dart';
import 'package:immich_mobile/extensions/build_context_extensions.dart';
import 'package:immich_mobile/extensions/datetime_extensions.dart';
import 'package:immich_mobile/extensions/string_extensions.dart';
import 'package:immich_mobile/generated/translations.g.dart';
import 'package:immich_mobile/presentation/widgets/people/people_sort_button.widget.dart';
import 'package:immich_mobile/presentation/widgets/people/person_circle_avatar.widget.dart';
import 'package:immich_mobile/providers/infrastructure/library_sort.provider.dart';
import 'package:immich_mobile/routing/router.dart';
import 'package:immich_mobile/utils/people.utils.dart';
import 'package:immich_mobile/widgets/common/search_field.dart';

@RoutePage()
class PeopleCollectionPage extends ConsumerStatefulWidget {
  const PeopleCollectionPage({super.key});

  @override
  ConsumerState<PeopleCollectionPage> createState() => _PeopleCollectionPageState();
}

class _PeopleCollectionPageState extends ConsumerState<PeopleCollectionPage> {
  final FocusNode _formFocus = FocusNode();
  String? _search;

  @override
  void dispose() {
    _formFocus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final people = ref.watch(Store.people.allWithStats());
    final sort = ref.watch(peopleSortProvider);

    return LayoutBuilder(
      builder: (context, constraints) {
        final isTablet = constraints.maxWidth > 600;
        final isPortrait = context.orientation == Orientation.portrait;

        return Scaffold(
          appBar: AppBar(
            automaticallyImplyLeading: _search == null,
            title: _search != null
                ? SearchField(
                    focusNode: _formFocus,
                    onTapOutside: (_) => _formFocus.unfocus(),
                    onChanged: (value) => setState(() => _search = value),
                    filled: true,
                    hintText: context.t.filter_people,
                    autofocus: true,
                  )
                : Text(context.t.people),
            actions: [
              IconButton(
                icon: Icon(_search != null ? Icons.close : Icons.search),
                onPressed: () {
                  setState(() => _search = _search == null ? '' : null);
                },
              ),
            ],
          ),
          body: SafeArea(
            child: people.when(
              data: (people) {
                final List<PersonCollectionItem> filtered;
                if (_search != null) {
                  filtered = people.where((item) {
                    return item.person.name.toLowerCase().removeDiacritics().contains(
                      _search!.toLowerCase().removeDiacritics(),
                    );
                  }).toList();
                } else {
                  filtered = people;
                }
                final sorted = sort.apply(filtered);
                return Column(
                  children: [
                    const Align(alignment: Alignment.centerLeft, child: PeopleSortButton()),
                    Expanded(
                      child: GridView.builder(
                        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: isTablet ? 6 : 3,
                          childAspectRatio: 0.72,
                          mainAxisSpacing: isPortrait && isTablet ? 36 : 0,
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        itemCount: sorted.length,
                        itemBuilder: (context, index) {
                          final item = sorted[index];
                          final person = item.person;

                          return Column(
                            key: ValueKey(person.id),
                            children: [
                              GestureDetector(
                                onTap: () {
                                  unawaited(context.pushRoute(PersonRoute(person: person)));
                                },
                                child: Material(
                                  shape: const CircleBorder(side: BorderSide.none),
                                  elevation: 3,
                                  child: PersonCircleAvatar(
                                    key: ValueKey(person.id),
                                    person: person,
                                    maxRadius: isTablet ? 100 / 2 : 96 / 2,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 12),
                              GestureDetector(
                                onTap: () => showNameEditModal(context, person),
                                child: person.name.isEmpty
                                    ? Text(
                                        context.t.add_a_name,
                                        style: context.textTheme.titleSmall?.copyWith(
                                          fontWeight: FontWeight.w500,
                                          color: context.colorScheme.primary,
                                        ),
                                      )
                                    : Padding(
                                        padding: const EdgeInsets.symmetric(horizontal: 16.0),
                                        child: Text(
                                          person.name,
                                          overflow: TextOverflow.ellipsis,
                                          style: context.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w500),
                                        ),
                                      ),
                              ),
                              if (_subtitle(context, sort.mode, item) case final subtitle?)
                                Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 8.0),
                                  child: Text(
                                    subtitle,
                                    overflow: TextOverflow.ellipsis,
                                    style: context.textTheme.labelSmall?.copyWith(
                                      color: context.colorScheme.onSurface.withAlpha(185),
                                    ),
                                  ),
                                ),
                            ],
                          );
                        },
                      ),
                    ),
                  ],
                );
              },
              error: (error, stack) => const Text("error"),
              loading: () => const Center(child: CircularProgressIndicator()),
            ),
          ),
        );
      },
    );
  }

  String? _subtitle(BuildContext context, PeopleSortMode mode, PersonCollectionItem item) {
    return switch (mode) {
      PeopleSortMode.nextBirthday =>
        item.person.birthDate == null
            ? null
            : DateFormat.yMMMMd(resolvedDateTimeLocale()).format(item.person.birthDate!),
      PeopleSortMode.itemCount => context.t.items_count(count: item.assetCount),
      PeopleSortMode.newestPhoto => null,
    };
  }
}
