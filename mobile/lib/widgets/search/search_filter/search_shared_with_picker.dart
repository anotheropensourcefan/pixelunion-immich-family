import 'package:flutter/material.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:immich_mobile/domain/models/user.model.dart';
import 'package:immich_mobile/extensions/build_context_extensions.dart';
import 'package:immich_mobile/generated/translations.g.dart';
import 'package:immich_mobile/presentation/pages/user_selection.page.dart';
import 'package:immich_mobile/models/search/search_filter.model.dart';
import 'package:immich_mobile/widgets/common/user_circle_avatar.dart';
import 'package:immich_mobile/widgets/search/search_filter/match_mode_toggle.dart';

class SearchSharedWithSelection {
  const SearchSharedWithSelection.me() : userId = null, userName = null, user = null;
  SearchSharedWithSelection.person(UserDto user) : user = user, userId = user.id, userName = user.name;
  const SearchSharedWithSelection.personRef({required String this.userId, required String this.userName}) : user = null;

  final UserDto? user;
  final String? userId;
  final String? userName;

  bool get isMe => userId == null;
}

class SearchSharedWithPicker extends HookConsumerWidget {
  const SearchSharedWithPicker({
    super.key,
    required this.onSelect,
    this.initialSharedWithMe = false,
    this.initialUserId,
    this.initialMode = SearchMatchMode.include,
    this.onModeChanged,
  });

  final ValueChanged<SearchSharedWithSelection?> onSelect;
  final bool initialSharedWithMe;
  final String? initialUserId;
  final SearchMatchMode initialMode;
  final ValueChanged<SearchMatchMode>? onModeChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selectedMe = useState(initialSharedWithMe);
    final selectedUserId = useState(initialUserId);
    final pickerMode = useState(initialMode);
    final usersAsync = ref.watch(usersProvider);

    void selectMe() {
      selectedMe.value = true;
      selectedUserId.value = null;
      onSelect(const SearchSharedWithSelection.me());
    }

    void selectPerson(UserDto user) {
      selectedMe.value = false;
      selectedUserId.value = user.id;
      onSelect(SearchSharedWithSelection.person(user));
    }

    return Column(
      children: [
        MatchModeToggle(
          mode: pickerMode.value,
          onChanged: (mode) {
            pickerMode.value = mode;
            onModeChanged?.call(mode);
          },
        ),
        ListTile(
          key: const Key('search_shared_with_me'),
          leading: const Icon(Icons.person_outline),
          title: Text(context.t.me),
          trailing: selectedMe.value ? Icon(Icons.check, color: context.colorScheme.primary) : null,
          onTap: selectMe,
        ),
        Expanded(
          child: usersAsync.maybeWhen(
            data: (users) {
              if (users.isEmpty) {
                return Center(child: Text(context.t.album_share_no_users));
              }

              return ListView.builder(
                itemCount: users.length,
                itemBuilder: (context, index) {
                  final user = users[index];
                  return ListTile(
                    key: Key('search_shared_with_${user.id}'),
                    leading: UserCircleAvatar(user: user),
                    title: Text(user.name),
                    subtitle: Text(user.email),
                    trailing: selectedUserId.value == user.id
                        ? Icon(Icons.check, color: context.colorScheme.primary)
                        : null,
                    onTap: () => selectPerson(user),
                  );
                },
              );
            },
            orElse: () => const Center(child: CircularProgressIndicator()),
          ),
        ),
      ],
    );
  }
}
