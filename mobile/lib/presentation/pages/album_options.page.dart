import 'dart:async';

import 'package:auto_route/auto_route.dart';
import 'package:collection/collection.dart';
import 'package:flutter/material.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:immich_mobile/domain/models/album/album.model.dart';
import 'package:immich_mobile/domain/models/user.model.dart';
import 'package:immich_mobile/domain/utils/album_hidden_description.dart';
import 'package:immich_mobile/extensions/build_context_extensions.dart';
import 'package:immich_mobile/extensions/theme_extensions.dart';
import 'package:immich_mobile/generated/translations.g.dart';
import 'package:immich_mobile/presentation/pages/search/paginated_search.provider.dart';
import 'package:immich_mobile/presentation/pages/user_selection.page.dart';
import 'package:immich_mobile/presentation/widgets/album/album_share.dart';
import 'package:immich_mobile/presentation/widgets/album/album_sync_folder_picker.widget.dart';
import 'package:immich_mobile/providers/auth.provider.dart';
import 'package:immich_mobile/providers/infrastructure/album.provider.dart';
import 'package:immich_mobile/providers/infrastructure/album_folder_sync.provider.dart';
import 'package:immich_mobile/providers/infrastructure/auto_album.provider.dart';
import 'package:immich_mobile/providers/infrastructure/current_album.provider.dart';
import 'package:immich_mobile/providers/infrastructure/remote_album.provider.dart';
import 'package:immich_mobile/providers/user.provider.dart';
import 'package:immich_mobile/routing/router.dart';
import 'package:immich_mobile/utils/album_access.utils.dart';
import 'package:immich_mobile/utils/auto_album_filter_summary.dart';
import 'package:immich_mobile/widgets/common/immich_toast.dart';
import 'package:immich_mobile/widgets/common/user_circle_avatar.dart';

@RoutePage()
class AlbumOptionsPage extends HookConsumerWidget {
  final RemoteAlbum album;
  const AlbumOptionsPage({super.key, required this.album});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final membersAsync = ref.watch(remoteAlbumMembersProvider(album.id));
    final companionId = ref.watch(companionAlbumIndexProvider).companionIdOf(album.id);
    final companionMembersAsync = companionId == null ? null : ref.watch(remoteAlbumMembersProvider(companionId));
    final userId = ref.watch(authProvider).userId;
    final activityEnabled = useState(album.isActivityEnabled);
    final isOwner = album.ownerId == userId;
    final owner = isOwner ? ref.watch(currentUserProvider) : null;
    final allUsers = isOwner ? null : ref.watch(usersProvider);
    final autoAlbum = ref.watch(autoAlbumProvider.select((records) => records[album.id]));
    final latestAlbum = ref.watch(remoteAlbumProvider.select((state) {
      for (final item in state.albums) {
        if (item.id == album.id) {
          return item;
        }
      }
      return album;
    }));
    final latestOptions = AlbumHiddenDescription.parse(latestAlbum.description);

    void showErrorMessage() {
      ContextHelper(context).pop();
      ImmichToast.show(
        context: context,
        msg: context.t.shared_album_section_people_action_error,
        toastType: ToastType.error,
        gravity: ToastGravity.BOTTOM,
      );
    }

    Future<void> leaveAlbum() async {
      try {
        await ref.read(remoteAlbumProvider.notifier).leaveAlbum(album.id, userId: userId);
        invalidateAlbumAccess(ref, album.id);
        if (!context.mounted) {
          return;
        }

        unawaited(context.navigateTo(const AlbumsRoute()));
      } catch (_) {
        showErrorMessage();
      }
    }

    Future<void> removeUserFromAlbum(UserDto user, {String? albumId}) async {
      final targetAlbumId = albumId ?? album.id;
      try {
        await ref.read(remoteAlbumProvider.notifier).removeUser(targetAlbumId, user.id);
        invalidateAlbumAccess(ref, targetAlbumId);
        invalidateAlbumAccess(ref, album.id);
      } catch (_) {
        showErrorMessage();
      }

      ContextHelper(context).pop();
    }

    Future<void> changeUserRole(UserDto user, AlbumUserRole role, {String? albumId}) async {
      final targetAlbumId = albumId ?? album.id;
      try {
        await ref.read(remoteAlbumProvider.notifier).updateUserRole(targetAlbumId, user.id, role);
        invalidateAlbumAccess(ref, targetAlbumId);
        invalidateAlbumAccess(ref, album.id);
        if (!context.mounted) {
          return;
        }
        ImmichToast.show(context: context, msg: context.t.album_role_updated, toastType: ToastType.success);
      } catch (_) {
        showErrorMessage();
        return;
      }

      ContextHelper(context).pop();
    }

    Future<void> addUsers() => inviteUsersToAlbum(context, ref, album);

    void handleUserClick(UserDto user, {required AlbumUserRole role, String? albumId}) {
      var actions = <Widget>[];

      if (user.id == userId) {
        actions = [
          ListTile(
            leading: const Icon(Icons.exit_to_app_rounded),
            title: Text(context.t.leave_album),
            onTap: leaveAlbum,
          ),
        ];
      }

      if (isOwner) {
        actions = [
          if (role != AlbumUserRole.editor)
            ListTile(
              leading: const Icon(Icons.edit_outlined),
              title: Text(context.t.album_make_editor),
              onTap: () => changeUserRole(user, AlbumUserRole.editor, albumId: albumId),
            ),
          if (role != AlbumUserRole.viewer)
            ListTile(
              leading: const Icon(Icons.visibility_outlined),
              title: Text(context.t.album_make_viewer),
              onTap: () => changeUserRole(user, AlbumUserRole.viewer, albumId: albumId),
            ),
          ListTile(
            leading: const Icon(Icons.person_remove_rounded),
            title: Text(context.t.remove_user),
            onTap: () => removeUserFromAlbum(user, albumId: albumId),
          ),
        ];
      }

      unawaited(
        showModalBottomSheet(
          backgroundColor: context.colorScheme.surfaceContainer,
          isScrollControlled: false,
          context: context,
          builder: (context) {
            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.only(top: 24.0),
                child: Column(mainAxisSize: MainAxisSize.min, children: [...actions]),
              ),
            );
          },
        ),
      );
    }

    Widget buildOwnerInfo() {
      if (isOwner) {
        return ListTile(
          leading: owner != null ? UserCircleAvatar(user: owner) : const SizedBox(),
          title: Text(album.ownerName, style: const TextStyle(fontWeight: FontWeight.w500)),
          subtitle: Text(owner?.email ?? "", style: TextStyle(color: context.colorScheme.onSurfaceSecondary)),
          trailing: Text(context.t.owner, style: context.textTheme.labelLarge),
        );
      } else {
        if (allUsers == null) {
          return const SizedBox();
        }

        return allUsers.maybeWhen(
          data: (users) {
            final user = users.firstWhereOrNull((u) => u.id == album.ownerId);

            if (user == null) {
              return const SizedBox();
            }

            return ListTile(
              leading: UserCircleAvatar(user: user),
              title: Text(user.name, style: const TextStyle(fontWeight: FontWeight.w500)),
              subtitle: Text(user.email, style: TextStyle(color: context.colorScheme.onSurfaceSecondary)),
              trailing: Text(context.t.owner, style: context.textTheme.labelLarge),
            );
          },
          orElse: () => const SizedBox(),
        );
      }
    }

    Widget memberTile(AlbumMember member, {String? albumId, bool favoritesOnly = false}) {
      final user = member.user;
      final canAct = userId == user.id || isOwner;
      return ListTile(
        leading: UserCircleAvatar(user: user),
        title: Text(user.name, style: const TextStyle(fontWeight: FontWeight.w500)),
        subtitle: Text(
          favoritesOnly ? '${user.email} · ${context.t.album_share_favorites_only_access}' : user.email,
          style: TextStyle(color: context.colorScheme.onSurfaceSecondary),
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(albumUserRoleLabel(context.t, member.role), style: context.textTheme.labelLarge),
            if (canAct) const Icon(Icons.more_horiz_rounded),
          ],
        ),
        onTap: canAct ? () => handleUserClick(user, role: member.role, albumId: albumId) : null,
      );
    }

    Padding buildSectionTitle(String text) {
      return Padding(
        padding: const EdgeInsets.all(16.0),
        child: Text(text, style: context.textTheme.bodySmall),
      );
    }

    Widget buildSharedUsersList() {
      return membersAsync.maybeWhen(
        data: (members) {
          final sharedMembers = members.where((member) => member.role != AlbumUserRole.owner).toList();
          final sharedIds = {for (final member in sharedMembers) member.user.id};
          final companionMembers =
              companionMembersAsync?.valueOrNull
                  ?.where((member) => member.role != AlbumUserRole.owner && !sharedIds.contains(member.user.id))
                  .toList() ??
              const <AlbumMember>[];

          return Column(
            children: [
              ListView.builder(
                primary: false,
                shrinkWrap: true,
                itemCount: sharedMembers.length,
                itemBuilder: (context, index) => memberTile(sharedMembers[index]),
              ),
              if (companionMembers.isNotEmpty) ...[
                buildSectionTitle(context.t.album_share_favorites_only),
                ListView.builder(
                  primary: false,
                  shrinkWrap: true,
                  itemCount: companionMembers.length,
                  itemBuilder: (context, index) =>
                      memberTile(companionMembers[index], albumId: companionId, favoritesOnly: true),
                ),
              ],
            ],
          );
        },
        orElse: () => const Center(child: CircularProgressIndicator()),
      );
    }

    return ProviderScope(
      overrides: [currentRemoteAlbumScopedProvider.overrideWithValue(album)],
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_ios_new_rounded),
            onPressed: () => context.maybePop(null),
          ),
          centerTitle: true,
          title: Text(context.t.options),
        ),
        body: ListView(
          children: [
            const SizedBox(height: 8),
            buildSectionTitle(context.t.album_sync),
            ListTile(
              leading: const Icon(Icons.sync),
              title: Text(context.t.album_sync_folders),
              subtitle: Text(
                latestOptions.syncFolders.isEmpty
                    ? context.t.album_sync_folders_none
                    : latestOptions.syncFolders.join(', '),
              ),
              onTap: () async {
                final selected = await pickAlbumSyncFolders(context, selected: latestOptions.syncFolders);
                if (selected == null || !context.mounted) {
                  return;
                }
                try {
                  await saveAlbumSyncFolders(ref, latestAlbum, selected);
                } catch (_) {
                  if (context.mounted) {
                    ImmichToast.show(
                      context: context,
                      msg: context.t.album_sync_failed,
                      toastType: ToastType.error,
                    );
                  }
                }
              },
            ),
            buildSectionTitle(context.t.auto_album),
            if (autoAlbum != null || latestOptions.hasAuto)
              ListTile(
                leading: const Icon(Icons.auto_fix_high),
                title: Text(context.t.auto_album_saved_filters),
                subtitle: Text(
                  searchFilterSummary(autoAlbum?.filter ?? latestOptions.filter!, context).join(' • '),
                ),
              ),
            ListTile(
              leading: const Icon(Icons.tune),
              title: Text(autoAlbum != null || latestOptions.hasAuto
                  ? context.t.auto_album_change_filters
                  : context.t.album_auto_add_filters),
              onTap: () {
                ref.read(paginatedSearchProvider.notifier).clear();
                ref.read(searchPreFilterProvider.notifier)
                  ..clear()
                  ..setFilter(autoAlbum?.filter ?? latestOptions.filter ?? AlbumHiddenDescription.emptySearchFilter());
                ref.read(autoAlbumEditProvider.notifier).start(album.id);
                unawaited(context.navigateTo(const SearchRoute()));
              },
            ),
            if (autoAlbum != null || latestOptions.hasAuto)
              ListTile(
                leading: const Icon(Icons.filter_alt_off_outlined),
                title: Text(context.t.album_auto_clear_filters),
                onTap: () async {
                  await ref.read(autoAlbumServiceProvider).clearFilters(album.id);
                  await ref.read(remoteAlbumProvider.notifier).refresh();
                  ref.read(autoAlbumProvider.notifier).reload();
                },
              ),
            if (isOwner)
              SwitchListTile.adaptive(
                value: activityEnabled.value,
                onChanged: (bool value) async {
                  activityEnabled.value = value;
                  await ref.read(remoteAlbumProvider.notifier).setActivityStatus(album.id, value);
                },
                activeThumbColor: activityEnabled.value ? context.primaryColor : context.themeData.disabledColor,
                dense: true,
                title: Text(
                  context.t.comments_and_likes,
                  style: context.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w500),
                ),
                subtitle: Text(
                  context.t.let_others_respond,
                  style: context.textTheme.labelLarge?.copyWith(color: context.colorScheme.onSurfaceSecondary),
                ),
              ),
            buildSectionTitle(context.t.shared_album_section_people_title),
            if (isOwner) ...[
              ListTile(
                leading: const Icon(Icons.person_add_rounded),
                title: Text(context.t.invite_people),
                onTap: () async => addUsers(),
              ),
              const Divider(indent: 16),
            ],
            buildOwnerInfo(),
            buildSharedUsersList(),
          ],
        ),
      ),
    );
  }
}
