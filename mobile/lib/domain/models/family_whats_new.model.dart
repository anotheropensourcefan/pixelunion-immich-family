import 'package:flutter/material.dart';
import 'package:immich_mobile/generated/translations.g.dart';

/// One family feature listed on Settings > What's new > PU Family.
class FamilyWhatsNewItem {
  final IconData icon;
  final String Function(Translations t) title;
  final String Function(Translations t) body;

  const FamilyWhatsNewItem({required this.icon, required this.title, required this.body});
}

/// A titled group of family features on the PU Family What's new tab.
class FamilyWhatsNewGroup {
  final String Function(Translations t) title;
  final List<FamilyWhatsNewItem> items;

  const FamilyWhatsNewGroup({required this.title, required this.items});
}

/// Family features added on top of PixelUnion, grouped for the What's new screen.
const familyWhatsNewGroups = <FamilyWhatsNewGroup>[
  FamilyWhatsNewGroup(
    title: _albumsGroup,
    items: [
      FamilyWhatsNewItem(
        icon: Icons.photo_album_outlined,
        title: _albumAccessTitle,
        body: _albumAccessBody,
      ),
      FamilyWhatsNewItem(
        icon: Icons.group_outlined,
        title: _shareOverlayTitle,
        body: _shareOverlayBody,
      ),
      FamilyWhatsNewItem(
        icon: Icons.filter_alt_outlined,
        title: _albumFiltersTitle,
        body: _albumFiltersBody,
      ),
      FamilyWhatsNewItem(
        icon: Icons.manage_accounts_outlined,
        title: _albumRolesTitle,
        body: _albumRolesBody,
      ),
      FamilyWhatsNewItem(
        icon: Icons.favorite_outline,
        title: _favoritesShareTitle,
        body: _favoritesShareBody,
      ),
      FamilyWhatsNewItem(
        icon: Icons.account_tree_outlined,
        title: _subalbumsTitle,
        body: _subalbumsBody,
      ),
      FamilyWhatsNewItem(
        icon: Icons.auto_fix_outlined,
        title: _autoAlbumsTitle,
        body: _autoAlbumsBody,
      ),
    ],
  ),
  FamilyWhatsNewGroup(
    title: _searchGroup,
    items: [
      FamilyWhatsNewItem(
        icon: Icons.search,
        title: _combinedSearchTitle,
        body: _combinedSearchBody,
      ),
      FamilyWhatsNewItem(
        icon: Icons.person_off_outlined,
        title: _peopleFiltersTitle,
        body: _peopleFiltersBody,
      ),
      FamilyWhatsNewItem(
        icon: Icons.select_all,
        title: _selectAllTitle,
        body: _selectAllBody,
      ),
    ],
  ),
  FamilyWhatsNewGroup(
    title: _peopleGroup,
    items: [
      FamilyWhatsNewItem(
        icon: Icons.account_circle_outlined,
        title: _featuredPhotoTitle,
        body: _featuredPhotoBody,
      ),
      FamilyWhatsNewItem(
        icon: Icons.merge_outlined,
        title: _mergeFacesTitle,
        body: _mergeFacesBody,
      ),
    ],
  ),
  FamilyWhatsNewGroup(
    title: _datesGroup,
    items: [
      FamilyWhatsNewItem(
        icon: Icons.edit_calendar_outlined,
        title: _fixDatesTitle,
        body: _fixDatesBody,
      ),
      FamilyWhatsNewItem(
        icon: Icons.edit_note_outlined,
        title: _metadataTitle,
        body: _metadataBody,
      ),
    ],
  ),
  FamilyWhatsNewGroup(
    title: _libraryGroup,
    items: [
      FamilyWhatsNewItem(
        icon: Icons.create_new_folder_outlined,
        title: _folderAlbumTitle,
        body: _folderAlbumBody,
      ),
      FamilyWhatsNewItem(
        icon: Icons.drive_file_move_outlined,
        title: _folderTargetTitle,
        body: _folderTargetBody,
      ),
      FamilyWhatsNewItem(
        icon: Icons.sort,
        title: _localSortTitle,
        body: _localSortBody,
      ),
      FamilyWhatsNewItem(
        icon: Icons.calendar_view_month_outlined,
        title: _groupYearTitle,
        body: _groupYearBody,
      ),
    ],
  ),
  FamilyWhatsNewGroup(
    title: _serversGroup,
    items: [
      FamilyWhatsNewItem(
        icon: Icons.swap_horiz,
        title: _switchServersTitle,
        body: _switchServersBody,
      ),
    ],
  ),
];

String _albumsGroup(Translations t) => t.whats_new_family_group_albums;
String _searchGroup(Translations t) => t.whats_new_family_group_search;
String _peopleGroup(Translations t) => t.whats_new_family_group_people;
String _datesGroup(Translations t) => t.whats_new_family_group_dates;
String _libraryGroup(Translations t) => t.whats_new_family_group_library;
String _serversGroup(Translations t) => t.whats_new_family_group_servers;

String _albumAccessTitle(Translations t) => t.whats_new_family_album_access_title;
String _albumAccessBody(Translations t) => t.whats_new_family_album_access_body;
String _shareOverlayTitle(Translations t) => t.whats_new_family_share_overlay_title;
String _shareOverlayBody(Translations t) => t.whats_new_family_share_overlay_body;
String _albumFiltersTitle(Translations t) => t.whats_new_family_album_filters_title;
String _albumFiltersBody(Translations t) => t.whats_new_family_album_filters_body;
String _albumRolesTitle(Translations t) => t.whats_new_family_album_roles_title;
String _albumRolesBody(Translations t) => t.whats_new_family_album_roles_body;
String _favoritesShareTitle(Translations t) => t.whats_new_family_favorites_share_title;
String _favoritesShareBody(Translations t) => t.whats_new_family_favorites_share_body;
String _subalbumsTitle(Translations t) => t.whats_new_family_subalbums_title;
String _subalbumsBody(Translations t) => t.whats_new_family_subalbums_body;
String _autoAlbumsTitle(Translations t) => t.whats_new_family_auto_albums_title;
String _autoAlbumsBody(Translations t) => t.whats_new_family_auto_albums_body;
String _combinedSearchTitle(Translations t) => t.whats_new_family_combined_search_title;
String _combinedSearchBody(Translations t) => t.whats_new_family_combined_search_body;
String _peopleFiltersTitle(Translations t) => t.whats_new_family_people_filters_title;
String _peopleFiltersBody(Translations t) => t.whats_new_family_people_filters_body;
String _selectAllTitle(Translations t) => t.whats_new_family_select_all_title;
String _selectAllBody(Translations t) => t.whats_new_family_select_all_body;
String _featuredPhotoTitle(Translations t) => t.whats_new_family_featured_photo_title;
String _featuredPhotoBody(Translations t) => t.whats_new_family_featured_photo_body;
String _mergeFacesTitle(Translations t) => t.whats_new_family_merge_faces_title;
String _mergeFacesBody(Translations t) => t.whats_new_family_merge_faces_body;
String _fixDatesTitle(Translations t) => t.whats_new_family_fix_dates_title;
String _fixDatesBody(Translations t) => t.whats_new_family_fix_dates_body;
String _metadataTitle(Translations t) => t.whats_new_family_metadata_title;
String _metadataBody(Translations t) => t.whats_new_family_metadata_body;
String _folderAlbumTitle(Translations t) => t.whats_new_family_folder_album_title;
String _folderAlbumBody(Translations t) => t.whats_new_family_folder_album_body;
String _folderTargetTitle(Translations t) => t.whats_new_family_folder_target_title;
String _folderTargetBody(Translations t) => t.whats_new_family_folder_target_body;
String _localSortTitle(Translations t) => t.whats_new_family_local_sort_title;
String _localSortBody(Translations t) => t.whats_new_family_local_sort_body;
String _groupYearTitle(Translations t) => t.whats_new_family_group_year_title;
String _groupYearBody(Translations t) => t.whats_new_family_group_year_body;
String _switchServersTitle(Translations t) => t.whats_new_family_switch_servers_title;
String _switchServersBody(Translations t) => t.whats_new_family_switch_servers_body;
