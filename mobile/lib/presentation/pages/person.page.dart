import 'dart:async';

import 'package:auto_route/auto_route.dart';
import 'package:flutter/material.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:immich_mobile/data/store.dart';
import 'package:immich_mobile/domain/models/person.model.dart';
import 'package:immich_mobile/extensions/build_context_extensions.dart';
import 'package:immich_mobile/domain/services/timeline.service.dart';
import 'package:immich_mobile/models/search/view_search_filter.dart';
import 'package:immich_mobile/presentation/widgets/people/person_option_sheet.widget.dart';
import 'package:immich_mobile/presentation/widgets/search/shared_filter_timeline.widget.dart';
import 'package:immich_mobile/providers/infrastructure/db.provider.dart';
import 'package:immich_mobile/providers/infrastructure/readonly_mode.provider.dart';
import 'package:immich_mobile/providers/infrastructure/timeline.provider.dart';
import 'package:immich_mobile/utils/person_timeline_assets.dart';
import 'package:immich_mobile/providers/user.provider.dart';
import 'package:immich_mobile/routing/router.dart';
import 'package:immich_mobile/utils/people.utils.dart';
import 'package:immich_mobile/widgets/common/person_sliver_app_bar.dart';

@RoutePage()
class PersonPage extends ConsumerStatefulWidget {
  final Person person;

  const PersonPage({super.key, required this.person});

  @override
  ConsumerState<PersonPage> createState() => _PersonPageState();
}

class _PersonPageState extends ConsumerState<PersonPage> {
  late Person _person;

  @override
  void initState() {
    super.initState();
    _person = widget.person;
  }

  Person get _currentPerson => ref.read(Store.people.byId(_person.id)).valueOrNull ?? _person;

  Future<void> handleEditName(BuildContext context) async {
    final outcome = await showNameEditModal(context, _currentPerson);
    if (outcome == null || !mounted) {
      return;
    }

    final merged = outcome.mergedInto;
    if (merged != null && merged.id != _person.id) {
      await this.context.replaceRoute(PersonRoute(person: merged));
      return;
    }

    if (outcome.name.isNotEmpty) {
      setState(() {
        _person = _currentPerson.copyWith(name: outcome.name);
      });
    }
  }

  Future<void> handleEditBirthday(BuildContext context) async {
    final birthday = await showBirthdayEditModal(context, _currentPerson);

    if (birthday != null) {
      setState(() {
        _person = _currentPerson.copyWith(birthDate: birthday);
      });
    }
  }

  Future<void> handleMergePeople(BuildContext context) async {
    final merged = await context.pushRoute<Person>(PersonMergeRoute(person: _currentPerson));
    if (merged == null || !mounted) {
      return;
    }

    await _showMergedPerson(merged);
  }

  Future<void> _showMergedPerson(Person merged) async {
    if (merged.id != _person.id) {
      await context.replaceRoute(PersonRoute(person: merged));
      return;
    }

    setState(() {
      _person = merged;
    });
  }

  Future<void> showOptionSheet(BuildContext context) {
    final readonly = ref.read(readonlyModeProvider);
    final person = _currentPerson;

    return showModalBottomSheet(
      context: context,
      backgroundColor: context.colorScheme.surface,
      isScrollControlled: false,
      builder: (context) {
        return PersonOptionSheet(
          onEditName: () async {
            await handleEditName(context);
            ContextHelper(context).pop();
          },
          onEditBirthday: () async {
            await handleEditBirthday(context);
            ContextHelper(context).pop();
          },
          onMergePeople: readonly
              ? null
              : () async {
                  ContextHelper(context).pop();
                  await handleMergePeople(this.context);
                },
          birthdayExists: person.birthDate != null,
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final livePerson = ref.watch(Store.people.byId(_person.id));
    if (livePerson.hasValue && livePerson.valueOrNull == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          context.maybePop();
        }
      });
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final person = livePerson.valueOrNull ?? _person;

    return SharedFilterTimeline(
      key: ValueKey(person.id),
      preset: personViewSearchFilter(person),
      origin: TimelineOrigin.person,
      createDefaultTimeline: (ref) {
        final user = ref.watch(currentUserProvider);
        if (user == null) {
          throw Exception('User must be logged in to view person timeline');
        }
        return ref.watch(timelineFactoryProvider).person(user.id, person.id);
      },
      loadViewAssets: (ref) async {
        final user = ref.read(currentUserProvider);
        if (user == null) {
          return const [];
        }
        return loadPersonTimelineAssets(
          ref.read(driftProvider).timelineRepository,
          userId: user.id,
          personId: person.id,
        );
      },
      appBar: PersonSliverAppBar(
        person: person,
        onNameTap: () => handleEditName(context),
        onBirthdayTap: () => handleEditBirthday(context),
        onShowOptions: () => showOptionSheet(context),
      ),
    );
  }
}
