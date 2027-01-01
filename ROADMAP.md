# Family Android roadmap

This fork is a family Android client on top of PixelUnion’s Immich fork. The app talks to **PixelUnion hosted** servers. Implementation stays **local / client-side**, or uses **existing Immich APIs**. PixelUnion cannot be patched from this repo.

Updates flow:

```text
Immich  →  PixelUnion (`pixelunion` remote)  →  this fork (`origin`)
```

Keep family changes small so PixelUnion merges stay manageable. Prefer new files and small hooks over rewriting Immich screens.

## Android identity

- Launcher name: **PixelUnion Family**
- Package name: `app.pixelunion.family`
- PixelUnion’s Play Store package remains `app.pixelunion.immich`, so both apps can be installed together
- Windows APK build steps: [`BUILD.md`](BUILD.md)
- Version name: `3.4.3-pu4-f2` (PixelUnion base `3.4.3`, PixelUnion tag `pu4`, family build `f2`)
- `versionCode`: `2` (started at `1` because `app.pixelunion.family` is a new package)

## Public repository name

- Required public name: `pixelunion-immich-family`
- Current public name: [`anotheropensourcefan/pixelunion-immich-family`](https://github.com/anotheropensourcefan/pixelunion-immich-family)
- Reason: this is a public repo, so the safer family name is required
- Status: New public GitHub repo. Local `origin` points at `pixelunion-immich-family`. The local folder is still `pixelunion-immich-gang`.

Status labels used below:

| Label        | Meaning                                                                                       |
| ------------ | --------------------------------------------------------------------------------------------- |
| Local        | Can be done in this Android/Flutter client, or with a desktop script against the existing API |
| Existing API | PixelUnion already exposes the Immich endpoint; the mobile app just does not use it yet       |
| Server       | Needs a PixelUnion/Immich server change; blocked on hosted PixelUnion                         |
| Workaround   | A local substitute that does not match the original request exactly                           |
| Later        | Idea only; do not implement now                                                               |

## Implementation rules

1. Prefer Drift/local UI when the data is already synced (`remoteAlbumUser`, album-asset joins, faces, favorites).
2. Use existing APIs for search, people, albums, and asset metadata. Do not add server routes.
3. Keep the PixelUnion merge surface small: branding, login, and family features only.
4. File bytes can be read on the phone: local originals, or `GET /api/assets/{id}/original` for remote-only assets. PixelUnion’s disk is never mounted.
5. Do not implement DigiKam cross-compatibility, genealogy, or calendar until the rest of this list is done.

## Priority order (easiest first)

1. Show album membership and album access on a photo; show access and roles on albums.
2. Filter the album list by access.
3. Select all photos in the current view.
4. Face profile photo and merge on Android (already available on the web).
5. Combined search filters: albums + favorites + people.
6. Person exclude / only-this-person / photos with no person. Done.
7. Show and set owner / editor / viewer on mobile.
8. Favorites-only sharing with companion albums. Naming is a one-time setting.
9. In-app filename date repair, with pattern confirmation before any write.
10. Metadata editor for fields the existing Immich APIs can save.
11. In-app create album from a selected local folder.
12. Later / low priority: DigiKam cross-compatibility, genealogy, calendar.
13. Sort by on On this device.
14. Switch between PixelUnion servers.
15. Group by Year.
16. Source folder and target album.
17. Subalbums via `{parent} > {album}` names.
18. Later / not necessary: link recognized people to a server name, a phone contact, a Geneanet id, and a PixelUnion user.
19. Automatic albums from a saved Search: combine any Search filters, then next to **Select all** use **Add to automatic album** / **Auto album** (wand icon). Later matching photos join that album. List auto albums on the Albums tab, change their filters, and optionally keep photos added by hand. A person-filter album can then be shared with that person.

---

## 1. See which albums a photo is in, and who has access to each album

**Original request:** Pouvoir voir dans quels albums chaque photo est + voir qui a accès à chaque album

**Status:** Implementation is in the app. Photo details list containing albums and who has access, with roles. Photos-tab tiles can show people with access or shared album names next to the cloud icon, or hide that overlay. Device retest of that overlay is still needed. Local-only photos still hide **Appears in**. **Local.**

**Device test:** Earlier pass was good. Follow-up overlay is now in the app. Device retest of the Photos-tab overlay is still needed.

**Current state**

- Remote photos list containing albums under **Appears in** in [`mobile/lib/presentation/widgets/asset_viewer/asset_details/appears_in_details.widget.dart`](mobile/lib/presentation/widgets/asset_viewer/asset_details/appears_in_details.widget.dart).
- Data comes from the local Drift join `albumsContainingAssetProvider` / `getAlbumsContainingAsset`. The server equivalent is `GET /api/albums?assetId=`.
- Local-only (not yet uploaded) photos do not show this section.
- Companion favorites albums stay hidden in **Appears in** when the parent album is also visible. Each visible album then shows members and roles through [`AlbumAccessMemberList`](mobile/lib/presentation/widgets/album/album_access_avatars.widget.dart).
- Photos-tab tiles show a share overlay beside the cloud icon ([`mobile/lib/presentation/widgets/images/thumbnail_tile.widget.dart`](mobile/lib/presentation/widgets/images/thumbnail_tile.widget.dart), [`mobile/lib/presentation/widgets/images/timeline_share_overlay.widget.dart`](mobile/lib/presentation/widgets/images/timeline_share_overlay.widget.dart)).
- Settings > Photo Grid can switch that overlay to people, album names, or hidden ([`mobile/lib/widgets/settings/asset_list_settings/asset_list_share_overlay_settings.dart`](mobile/lib/widgets/settings/asset_list_settings/asset_list_share_overlay_settings.dart)). Default is people.

**How to implement**

1. Keep the existing Appears-in list.
2. For each album, load members from local `remoteAlbumUser` rows ([`mobile/lib/data/db/main/table/remote/album_user.dart`](mobile/lib/data/db/main/table/remote/album_user.dart)).
3. Show avatars or names plus role (`owner` / `editor` / `viewer`) on the photo details sheet.
4. Tapping an album still opens the album; tapping access can open album options.

**Effort:** Small. No server change.

**Follow-up after device test**

1. Keep the existing photo-details access list.
2. On Photos-tab tiles, add a small overlay beside the cloud icon.
3. Default overlay: avatars of people who have access through shared albums.
4. Add a Photo Grid setting: people / album names / hidden.

---

## 2. Profile photos

**Original request:** Photos de profil -> sur l'ordi

**Status:** Implementation is in the app. Person faces and user avatars already show. **Local / Existing API.**

**Device test:** No comment.

**Current state**

- Immich/PixelUnion web already shows user profile images and person thumbnails.
- Mobile shows person faces in people views (`PersonCircleAvatar`). User avatars already exist (`UserCircleAvatar`).
- Item 3 covers changing those photos.

**How to implement on Android**

- Reuse existing person thumbnail and user avatar widgets.
- No new server work. Treat this as UI polish if a family screen still hides profile photos.

**Effort:** Small, only if a screen is missing them.

---

## 3. Change the profile photo of a recognized face

**Original request:** Changer les photos de profil des visages reconnus

**Status:** Implementation is in the app. **Select featured photo** loads that person’s photos from the local database. On a photo with named people, **Set as profile picture** can set a person’s featured photo or the signed-in user’s avatar. Earlier false errors after a 2xx save, stale avatars, and local-only asset ids are addressed in code. Device retest is still needed. Remaining: until the app restarts, avatars show the full chosen photo thumbnail, not the later cropped face; that preview is in-memory; the server still returns 400 if the photo has no usable face. **Existing API.**

**Device test:** Earlier follow-up asked for a working picker, a photo-level **Set as profile picture**, and a faster update without error toasts. Those points are now in the app. Device retest is still needed.

**Current state**

- Person options include **Select featured photo** ([`mobile/lib/presentation/widgets/people/person_option_sheet.widget.dart`](mobile/lib/presentation/widgets/people/person_option_sheet.widget.dart), [`mobile/lib/presentation/pages/person_featured_photo.page.dart`](mobile/lib/presentation/pages/person_featured_photo.page.dart)). The picker loads that person’s photos from the local timeline database.
- Photo three-dots **Set as profile picture** uses the remote asset id ([`mobile/lib/presentation/actions/set_profile_picture.action.dart`](mobile/lib/presentation/actions/set_profile_picture.action.dart), [`mobile/lib/utils/person_avatar.dart`](mobile/lib/utils/person_avatar.dart)).
- If the photo has named people, a sheet offers those people or the signed-in user’s own avatar. If it has no named person, the action still opens the user crop flow.
- [`PersonApiRepository.update`](mobile/lib/data/server/person.dart) sends `featureFaceAssetId`. A 2xx is treated as success even when the response body cannot be parsed. Local person rows are cache-busted after the save.
- After a save, [`personFeaturedPreviewProvider`](mobile/lib/data/store/person.dart) keeps an in-memory asset-id preview. [`PersonCircleAvatar`](mobile/lib/presentation/widgets/people/person_circle_avatar.widget.dart) then shows that photo’s thumbnail immediately.
- Remaining: that preview lives only in memory and uses the full chosen photo thumbnail. After restart, avatars go back to `/people/{id}/thumbnail` once the server crop exists. PixelUnion still rejects a featured photo with `Invalid assetId for feature face or asset is offline` (HTTP 400) when the photo has no usable face for that person. The client still shows that rejection as an error, which is correct.

**How to implement**

1. On a person page, add “Use as profile photo” for a selected face/asset.
2. Call `PUT /api/people/{id}` with `featureFaceAssetId`.
3. Refresh the local person row so the new thumbnail shows immediately.

**Effort:** Small to medium. No server change.

**Follow-up after device test**

1. Fix **Select featured photo** so it lists that person’s photos.
2. On a photo with identified people, add **Set as profile picture** in the three-dots menu.
3. If the photo has several people, let the user pick one of those people only.
4. Keep a separate choice to set the signed-in user’s own profile picture.

---

## 4. Merge several recognized faces

**Original request:** Fusionner plusieurs visages reconnus

**Status:** Implementation is in the app. Person page can merge selected faces with `POST /api/people/merge`. Merge is capped at 5 people. Naming a person whose name already exists proposes merging into that existing person. Device retest is still needed. **Existing API.**

**Device test:** Earlier note: not tested yet, with a follow-up to propose a merge when a chosen name already exists. Auto-merge is now in the app. Device retest is still needed.

**Current state**

- Person options include **Merge** ([`mobile/lib/presentation/widgets/people/person_option_sheet.widget.dart`](mobile/lib/presentation/widgets/people/person_option_sheet.widget.dart), [`mobile/lib/presentation/pages/person_merge.page.dart`](mobile/lib/presentation/pages/person_merge.page.dart)).
- Merge is capped at 5 people. API: `POST /api/people/merge`.
- [`PersonApiRepository.merge`](mobile/lib/data/server/person.dart) treats a 2xx as success even when the body is missing or unexpected.
- Saving a name that already exists opens [`PersonNameMergeDialog`](mobile/lib/presentation/widgets/people/person_name_merge_dialog.widget.dart). The user can merge into the existing person, keep the names separate, or cancel.
- Web merge UI remains `MergeFaceSelector.svelte` and `PersonMergeSuggestionModal.svelte`.

**How to implement**

1. On the people list or a person page, add Merge.
2. Let the user pick one or more other people to merge into the current person.
3. Call `POST /api/people/merge` with `{ ids: [target, ...others] }`.
4. Refresh local people/faces after success.
5. When saving a person name, if another visible person already has that name, propose merging into the existing person. The user can merge, keep the names separate, or cancel.

**Effort:** Medium. No server change.

---

## 5. Album list: see who has access, and filter that list by access

**Original request:** Dans la liste des albums, voir qui y a accès, et pouvoir filtrer par accès cette même liste

**Status:** Implementation is in the app. Album list tiles and cards show who has access and roles. Filters are three buttons: **All**, **Shared with**, and **I am**. Device retest of those three buttons is still needed. **Local.**

**Device test:** Access display was good. Follow-up asked for **All** / **Shared with** / **I am**. Those buttons are now in the app. Device retest is still needed.

**Current state**

- Album page shows shared-user avatars ([`mobile/lib/widgets/album/remote_album_shared_user_icons.dart`](mobile/lib/widgets/album/remote_album_shared_user_icons.dart)).
- Album options lists names, emails, and roles ([`mobile/lib/presentation/pages/album_options.page.dart`](mobile/lib/presentation/pages/album_options.page.dart)).
- Album list tiles and grid cards show access avatars and roles ([`mobile/lib/presentation/widgets/album/album_tile.dart`](mobile/lib/presentation/widgets/album/album_tile.dart), [`mobile/lib/presentation/widgets/album/album_selector.widget.dart`](mobile/lib/presentation/widgets/album/album_selector.widget.dart)).
- Albums-tab filters are **All**, **Shared with**, and **I am**. **Shared with** opens me plus the people list. **I am** opens owner, editor, or viewer. The same query uses local `remoteAlbumUser`.
- Companion albums stay hidden on the Albums tab when their parent is visible. Item 19 adds an **Auto albums** filter next to those three buttons.

**How to implement**

1. On each album list tile or card, show member avatars from local `remoteAlbumUser`.
2. Extend album list filters, for example:
   - shared with person X
   - I am owner
   - I am editor
   - I am viewer
3. Apply those filters in the local album query ([`mobile/lib/domain/services/remote_album.service.dart`](mobile/lib/domain/services/remote_album.service.dart) and [`mobile/lib/presentation/widgets/album/album_selector.widget.dart`](mobile/lib/presentation/widgets/album/album_selector.widget.dart)).

**Effort:** Medium. No server change. Roles are already synced.

**Follow-up after device test**

1. Keep only three album-list filter buttons: **All**, **Shared with**, **I am**.
2. **Shared with** asks for me or another person.
3. **I am** asks for owner, editor, or viewer.

---

## 6. Combined filters: album + another album + favorites + a person

**Original request:** Combiner des filtres : 1 album + 1 autre album + les favs + 1 personne

**Status:** Implementation is in the app. Search can combine albums, favorites, people, **Shared with**, and **I am**. Those two access filters can combine with the other Search chips. Device retest of **Shared with** and **I am** is still needed. **Existing API / Local.**

**Device test:** Earlier pass was brilliant. Follow-up asked for Search **Shared with** and **I am**. Those filters are now in the app. Device retest is still needed.

**Current state**

- Mobile Search combines people, albums, favorites, tags, dates, location, camera, media type, **Shared with**, and **I am** ([`mobile/lib/models/search/search_filter.model.dart`](mobile/lib/models/search/search_filter.model.dart), [`mobile/lib/presentation/pages/search/search.page.dart`](mobile/lib/presentation/pages/search/search.page.dart)).
- **Shared with** picks me or another person. **I am** picks owner, editor, or viewer, the same pattern as the Albums tab.
- Metadata Search sends structured `filter`. Included albums use `albumIds.all`. Access filters first resolve matching album ids from local `remoteAlbumUser`, then restrict Search to those albums ([`mobile/lib/domain/services/search.service.dart`](mobile/lib/domain/services/search.service.dart), [`mobile/lib/models/search/structured_search_filter.dart`](mobile/lib/models/search/structured_search_filter.dart)).
- If the Search is only **Shared with** / **I am**, the app can load matching photos from the local database.
- CLIP / context Search still has the ranked-page limit described in item 19.

**How to implement**

1. Add an album picker to Search, multi-select.
2. Extend `SearchFilter` with selected albums.
3. Send `albumIds` (and `isFavorite` / `personIds`) on `POST /api/search/metadata`. Prefer structured `filter` if the generated Dart client supports it after codegen.
4. Keep existing people and favorites chips so the combination is album AND album AND favorites AND person.

**Local alternative:** query Drift (`remoteAlbumAsset`, faces, favorites) when the library is fully synced. The Search API is more reliable for large libraries.

**Effort:** Medium. No server change.

---

## 7. Exclude a person, “only this person”, photos with no person

**Original request:** Pouvoir exclure, pouvoir dire 'seulement ça' (pour 1 personne, donc exclure les autres) ; pouvoir tout exclure et donc avoir les photos sans personne

**Status:** Implementation is in the app. Search can include or exclude people, keep only one person, and find photos with no person. The same include/exclude switch applies to the other Search filters. **Existing API.**

**Device test:** Awesome.

**Current state**

- Search pickers have an Include / Exclude switch. Selected people keep their mode, so include and exclude can mix.
- “Only this person” includes that person and excludes every other known person.
- “Photos with no person” sends `hasPeople: { eq: false }`.
- Metadata Search uses structured `filter` and cursor pagination.

**How to implement**

1. Give each selected person a mode: include / exclude.
2. “Only this person” = include that person **and** exclude every other known person, or use include-one plus a dedicated only-this flag if the UI stays simpler.
3. “Photos with no person” = send `hasPeople: { eq: false }` (or a local Drift query for assets with no visible faces).
4. Switch Search requests to structured `filter` so include, exclude, and no-people can combine with albums and favorites.

**Effort:** Medium. No server change if PixelUnion’s current Immich version still serves structured search (this fork is v3.4.3).

---

## 8. Share only album favorites; roles editor / viewer / owner

**Original request:** Option pour ne partager que les favoris de l'album quand on partage l'album (je vois pas tout, mais pas les autres) ; donner ça comme accès : éditeur / visionneur / visionneur light / propriétaire

The family flow is: the owner still sees the whole original album; the other person is shared a companion album that contains only that album’s favorites. **Viewer light** is not needed. On the family Android app the owner still sees **one** album. The two server names only show up on PC, web, and official apps.

**Status:** Implementation is in the app for 8a and 8b. Device retest is still needed. Item 17 access inheritance stays independent and does not cascade. **Local / Existing API.**

**Device test:** Previous note was WIP. Role picker, change role, favorites-only companion albums, and the naming setting are now in the app. Device retest is still needed.

### 8a. Show and set owner / editor / viewer

**Status:** Implementation is in the app. Roles show on album options, lists, and photo details. Share lets the owner pick editor or viewer. Album options can change an existing member between editor and viewer. Device retest is still needed. **Local / Existing API.**

- Server roles are already `owner`, `editor`, `viewer` ([`server/src/enum.ts`](server/src/enum.ts)).
- Web can change a member’s role (`updateAlbumUser`).
- Mobile share picker defaults to editor and lets the owner choose editor or viewer ([`mobile/lib/presentation/pages/user_selection.page.dart`](mobile/lib/presentation/pages/user_selection.page.dart)).
- Album options show each member’s role and, for the owner, **Make editor** / **Make viewer** ([`mobile/lib/presentation/pages/album_options.page.dart`](mobile/lib/presentation/pages/album_options.page.dart)). The change uses `PUT /api/albums/{id}/user/{userId}`.

**How to implement:** show the three existing roles on album options and on share; let the owner pick editor or viewer when adding someone; call `PUT /api/albums/{id}/user/{userId}` to change role.

### 8b. Favorites-only share via companion album

**Status:** Implementation is in the app. Share can send the original album or a favorites-only companion album. Naming is a one-time setting. The family Android album list hides companion albums when the parent is visible. Device retest is still needed. **Local / Existing API.** No server role change. Item 17 stays independent.

- For each family album, the Android app maintains a companion album that holds only that album’s favorites.
- The owner keeps using the original album and sees every photo in it.
- The family Android app shows **one** album. Companion albums stay hidden or grouped there.
- Official web, PC, and PixelUnion apps see both albums as normal albums. The companion is the album that gets shared for favorites-only access.
- Recipients never get a favorites-only view of the original album.

**Naming is a setting, set once**

- Choose which album is marked: the original, or the favorites album.
- Choose prefix or suffix.
- Choose the marker text. Default marker: ` 🤍`.
- Default if the user never opens the setting: keep the original name clean, mark the favorites album. Example: original `Vacances`, companion `Vacances 🤍`.
- After that, renaming a parent album updates the companion name from the same rule.

**How to implement**

1. Store the naming setting locally. Create or find the companion from that rule, not from a hardcoded suffix.
2. Keep membership in sync: assets that are in the parent album **and** favorited by the owner belong in the companion album; unfavorited or removed assets come out. Favorite flags already live on `remote_asset_entity.isFavorite`.
3. Share the companion album with existing `owner` / `editor` / `viewer` roles through [`mobile/lib/domain/services/remote_album.service.dart`](mobile/lib/domain/services/remote_album.service.dart).
4. Hide or group companion albums in the family Android album list. Official apps still show them under their server names.
5. On share, offer “share all” (original album) or “share favorites only” (the companion album). If the parent album is renamed, rename the companion with the stored naming rule.

**Effort:** 8a medium. 8b medium. No server change.

**Current state**

- [`CompanionAlbumService`](mobile/lib/domain/services/companion_album.service.dart) creates or finds the companion from the stored naming rule, keeps membership in sync with owner favorites, and renames the companion when the parent is renamed.
- Settings > Albums holds the naming setting: which album is marked, prefix or suffix, and marker text. Default marker: ` 🤍`. Default marks the favorites album ([`mobile/lib/widgets/settings/album_settings/album_favorites_naming_settings.dart`](mobile/lib/widgets/settings/album_settings/album_favorites_naming_settings.dart)).
- Share offers **Share all** or **Share favorites only**. Favorites-only invites the companion album ([`mobile/lib/presentation/widgets/album/album_share.dart`](mobile/lib/presentation/widgets/album/album_share.dart)).
- The family Android Albums tab, album pickers, and photo **Appears in** hide a companion when its parent is also visible. Official web, PC, and PixelUnion apps still show both server names.
- Album options list favorites-only members under a separate heading when they are shared only on the companion.
- Sharing a parent still does not share subalbums. That stays item 17 WIP.

---

## 9. Metadata, dates, and DigiKam

**Original request:** Compatibilité avec Digikam

The family goal is Immich/PixelUnion metadata. DigiKam cross-compatibility is **not a priority**.

Immich already returns a subset as `exifInfo` ([`mobile/lib/domain/models/exif.model.dart`](mobile/lib/domain/models/exif.model.dart)): date, GPS, camera, description, rating, size. Filename is available as asset `name` / original filename. Extra EXIF/XMP can be read on the device if useful, from a local original or by downloading `GET /api/assets/{id}/original` ([`mobile/lib/utils/image_url_builder.dart`](mobile/lib/utils/image_url_builder.dart)).

Do **not** plan:

- Making downloaded originals DigiKam-complete.
- Rewriting original files on the phone and putting them back on PixelUnion.
- Delete-and-reupload as a metadata strategy. That path creates a **new asset id** and drops albums, faces, favorites, and shares unless the app rebuilds them. It is rejected / low priority.

### 9a. Complete metadata editor

**Original request:** Un éditeur de métadonnées complet

**Status:** Implementation is in the app for the fields existing Immich APIs can save: date, location, description, tags, and rating. Extra EXIF/XMP display is still optional and absent. Full DigiKam write/search remains **Server**, and is **not a priority**. **Local / Existing API.**

**Device test:** One question: where is rating stored, displayed, and modified?

**Rating**

- Stored on the server as the asset rating, saved with `PUT /api/assets/{id}`. Local Drift keeps it on the remote asset EXIF row.
- Displayed and edited in the photo details sheet, under **Star rating**, with [`RatingDetails`](mobile/lib/presentation/widgets/asset_viewer/asset_details/rating_details.widget.dart).
- Search can filter by star rating.
- All of that UI is hidden unless the account preference **ratings** is enabled. That switch lives on the web/user feature settings, not as a family-only control. If the photo sheet shows no stars, enable ratings for the account first.

**Current state**

- Mobile can already edit, for owned assets: date/time, location, description, tags, rating.
- Immich XMP support is a subset: description, rating, date, GPS, tags including `digiKam:TagsList` ([`docs/docs/features/xmp-sidecars.md`](docs/docs/features/xmp-sidecars.md)).
- Other DigiKam/IPTC/EXIF fields are not searchable in Immich.

**How to implement locally**

1. Expand the Android asset details editor for fields the existing APIs already allow: `PUT /api/assets/{id}` (`dateTimeOriginal`, lat/long, description, rating, favorite) and tag APIs.
2. Keep bulk edit from multi-select sheets.
3. Optional: show extra EXIF/XMP fields from the file in the family app. Do not rewrite originals or re-upload them to persist those extra fields.

**Effort:** Medium for the fields existing APIs can write. DigiKam file rewrite is out of the near-term plan.

### 9b. Fix dates on import

**Original request:** Corriger les dates à l'import : voir Immich-Metadata-Update sur Github

**Status:** Implementation is in the app. The overview lists patterns that still need a date, hides already-correct groups by default, and opens unmatched filenames as a reviewable block. Pattern review happens on the list/grid screen. Each photo can keep its current date or take the filename date. Manual unmatched dates are saved in the description, never in the filename. Device retest is still needed. **Local / Existing API.**

**Device test:** Follow-up asked for unmatched review, already-correct hiding, list/grid confirmation, current versus filename dates, and description recording for unmatched photos. That flow is now in the app. Device retest is still needed. Filenames are never renamed.

**Current state**

- Dates are often missing from metadata but present in the filename. Example: `20261218 photo de mamie` means 18 December 2026.
- Library > **Fix photo dates** scans filenames, assigns each photo to the most specific pattern, and shows simple count cards ([`mobile/lib/presentation/pages/filename_date_repair.page.dart`](mobile/lib/presentation/pages/filename_date_repair.page.dart)).
- The overview has no Accept / Edit / Reject and no Apply button. Opening a pattern shows current date and time, then the filename date when the calendar day differs ([`mobile/lib/presentation/pages/filename_date_pattern_grid.page.dart`](mobile/lib/presentation/pages/filename_date_pattern_grid.page.dart)).
- Each photo can be opened in the viewer, kept, or written. **Accept all** writes the remaining filename dates on that pattern screen. Already-correct calendar dates are never rewritten.
- Unmatched filenames open a Search-style list/grid. A manual date change writes `dateTimeOriginal` and records the date in the description ([`mobile/lib/domain/filename_date/filename_date_description.dart`](mobile/lib/domain/filename_date/filename_date_description.dart)).
- Reload rescans filenames, descriptions, and local handled ids. Review decisions persist on the device.
- The referenced desktop tool is [FlorianKrauseResearch/Immich-Metadata-Update](https://github.com/FlorianKrauseResearch/Immich-Metadata-Update). It is optional extra help, not the primary path.

**How to implement**

1. Scan asset filenames for local photos and for already imported remote assets.
2. Detect one or more regex/date patterns. The library may use different patterns for different photo sets.
3. Show detected patterns and example matches. **Do not change any date until the user confirms.**
4. Let the user keep the current date or use the filename date, and accept, edit, or reject each pattern on the list/grid screen.
5. Write confirmed dates with existing `PUT /api/assets/{id}` `dateTimeOriginal`.
6. Keep unmatched filenames reviewable so the user can set a date, record it in the description, or add a custom pattern. Never rename the file.

**Effort:** Medium to hard. No server change.

---

## 10. Select all photos in a view

**Original request:** Pouvoir tout sélectionner dans une vue

**Status:** Implementation is in the app. Select all / Deselect all works on timeline, album, favorites, person, search, and Library **Folders**. Search Select all loads remaining result pages. Device retest of Folders Select all is still needed. **Local.**

**Device test:** Earlier pass was good. Folders Select all is now in the app. Device retest of that Folders control is still needed.

**Current state**

- Timeline views show **Select all** / **Deselect all**, including Search, albums, favorites, and person pages ([`mobile/lib/presentation/widgets/timeline/select_all_timeline_button.widget.dart`](mobile/lib/presentation/widgets/timeline/select_all_timeline_button.widget.dart)).
- Search Select all loads remaining result pages through [`PaginatedSearchNotifier.loadAllRemaining`](mobile/lib/presentation/pages/search/paginated_search.provider.dart).
- Library **Folders** shows Select all on the current folder photo view ([`mobile/lib/pages/library/folder/folder.page.dart`](mobile/lib/pages/library/folder/folder.page.dart)). Readonly mode hides it.
- Timeline day/month/year headers can still select a bucket.
- Backup album picker select-all still selects **albums**, not photos.

**How to implement**

1. Add Select all / Deselect all on the current photo view (timeline, album, search, favorites, person, folder).
2. Load the assets of the current `TimelineService` (or the current search result pages) and call the existing multiselect notifier.
3. For large libraries, select all loaded assets first; if the view is paginated, either page through or warn that only loaded photos are selected.
4. Keep readonly mode from offering select-all.

**Effort:** Small to medium. No server change.

---

## 11. Easier import

**Original request:** Importation plus facile — https://pixelunion.eu/fr/blog/immich-folder-album-creator

**Status:** Implementation is in the app. The app can create or reuse an album from a selected local folder, upload missing photos, and add them. After confirmation, hashing and upload continue in the background with a progress banner and Cancel. Library > **On this device** has **Import as album** on the full list and on an opened folder. Target picking is item 16. Device retest of background upload and **Import as album** is still needed. **Local / Existing API.** The linked desktop tool is the wrong primary tool for hosted PixelUnion.

**Device test:** Earlier pass was good. Background upload and **Import as album** on **On this device** are now in the app. Device retest of those follow-ups is still needed.

**Current state**

- PixelUnion’s blog points at [Salvoxia/immich-folder-album-creator](https://github.com/Salvoxia/immich-folder-album-creator).
- That tool builds albums from an **external library** folder tree mounted on the Immich server.
- PixelUnion blocks `/api/libraries` ([`server/src/middleware/blocked-route.guard.ts`](server/src/middleware/blocked-route.guard.ts)).
- folder-album-creator **3.0.0** targets Immich **v4**. This fork is Immich **v3.4.3**.
- In-app flow: Library quick access, [`FolderAlbumPage`](mobile/lib/presentation/pages/folder_album.page.dart), and [`FolderAlbumJobNotifier`](mobile/lib/providers/infrastructure/folder_album_job.provider.dart). After confirm, the page pops and the job continues in the background with [`FolderAlbumProgressBanner`](mobile/lib/presentation/widgets/album/folder_album_progress_banner.widget.dart) and Cancel.
- **On this device** list rows, the opened local folder timeline, and the list app bar can start **Import as album** ([`mobile/lib/presentation/pages/local_album.page.dart`](mobile/lib/presentation/pages/local_album.page.dart), [`mobile/lib/presentation/pages/local_timeline.page.dart`](mobile/lib/presentation/pages/local_timeline.page.dart)).
- [`SyncLinkedAlbumService`](mobile/lib/domain/services/sync_linked_album.service.dart) can create or reuse a remote album for a local folder without requiring the global `syncAlbums` backup setting. Item 16 stores a possibly different target name on `linkedRemoteAlbumId`.

**How to implement**

1. Add an in-app action: **Create album from selected local folder**.
2. Let the user pick a device folder / local album already known to the app.
3. Create or reuse a remote album, upload missing photos if needed, then add the uploaded assets.
4. Reuse local-album linking from `SyncLinkedAlbumService`, without requiring the global `syncAlbums` backup setting.
5. Computer import can still use Immich CLI or the web UI, then the normal album API. Do not use Salvoxia folder-album-creator or `/api/libraries`.

Do not depend on PixelUnion enabling external libraries.

**Effort:** Medium. No server change.

**Follow-up after device test**

1. Start folder-to-album upload without locking the whole app.
2. Show progress in a way that still lets the user browse photos, albums, and settings.
3. Keep cancel available, and still open the album when the job finishes if the user is waiting for it.

---

## 13. Sort by on On this device

**Original request:** a way to sort by in a list. Confirmed list: **On this device**.

**Status:** Implementation is in the app. The full **On this device** list can sort by folder name, item count, or newest photo, including reverse order, and the choice is persisted. The Library preview card stays newest-first. Device retest is still needed. **Local.**

**Current state**

- Library card and full list: [`mobile/lib/presentation/pages/library.page.dart`](mobile/lib/presentation/pages/library.page.dart), [`mobile/lib/presentation/pages/local_album.page.dart`](mobile/lib/presentation/pages/local_album.page.dart).
- Title comes from `on_this_device` in [`mobile/lib/widgets/common/local_album_sliver_app_bar.dart`](mobile/lib/widgets/common/local_album_sliver_app_bar.dart).
- The full list has [`LocalAlbumSortButton`](mobile/lib/presentation/widgets/album/local_album_sort_button.widget.dart) for folder name, item count, and newest photo. Tapping the current mode again reverses the order.
- Sort mode and reverse are stored in local album settings and applied by [`localAlbumProvider`](mobile/lib/providers/infrastructure/album.provider.dart).
- The repository already supports `name`, `assetCount`, and `newestAsset` ([`mobile/lib/infrastructure/repositories/local_album.repository.dart`](mobile/lib/infrastructure/repositories/local_album.repository.dart)).
- [`localAlbumPreviewProvider`](mobile/lib/providers/infrastructure/album.provider.dart) keeps the Library card on newest photos.

**How to implement**

1. Add a Sort by control on the On this device list, using the remote album sort menu as the UI pattern.
2. Offer at least folder name, item count, and newest photo. Allow reverse order.
3. Persist the choice locally. Apply it to the full On this device list.
4. Keep the library preview card usable; it can follow the same sort or stay on newest photos.

**Effort:** Small. No server change.

---

## 14. Switch between PixelUnion servers

**Original request:** a quick way to switch the server between multiple servers. Above **Sign out**, show **Switch to {server name}**. Show as many buttons as servers the user has access to.

**Status:** Implementation is in the app. The profile menu lists **Switch to {server name}** above Sign out for every other PixelUnion server already signed into on this phone. A still-valid saved session is restored; otherwise login opens for that host. Sign out still signs out of the current server only. Discovering the full portal environment list stays out of scope. **Local.**

**Current state**

- Profile menu is [`mobile/lib/widgets/common/app_bar_dialog/app_bar_dialog.dart`](mobile/lib/widgets/common/app_bar_dialog/app_bar_dialog.dart). Switch rows sit above Sign out ([`mobile/lib/widgets/common/app_bar_dialog/app_bar_switch_servers.dart`](mobile/lib/widgets/common/app_bar_dialog/app_bar_switch_servers.dart)).
- Saved servers, display names, and parked sessions live in [`mobile/lib/services/pu_saved_servers.service.dart`](mobile/lib/services/pu_saved_servers.service.dart). Switching is [`mobile/lib/services/pu_server_switch.service.dart`](mobile/lib/services/pu_server_switch.service.dart).
- PixelUnion login still picks one `*.pixelunion.eu` environment through the portal ([`mobile/lib/services/pu_login.service.dart`](mobile/lib/services/pu_login.service.dart)). After that login, the host is added to the local list.
- The profile drawer still shows the server URL ([`mobile/lib/widgets/common/app_bar_dialog/app_bar_server_info.dart`](mobile/lib/widgets/common/app_bar_dialog/app_bar_server_info.dart)).
- Networking “endpoint switching” only swaps LAN/external URLs for the **same** server.

**How to implement**

1. Keep a local list of PixelUnion servers this user has signed into on the phone: host, display name, and saved session.
2. Use the PixelUnion subdomain / host as `{server name}` unless a friendlier name is already stored.
3. In the profile menu, immediately above Sign out, add one **Switch to {server name}** button for every other saved server.
4. Switching restores that server’s saved session when the token is still valid. If it is not, open login for that host.
5. Sign out still signs out of the current server only.
6. This repo has no PixelUnion portal API that lists every environment the account can access. The first version uses servers already signed into on this device. Discovering the full portal list stays out of scope unless PixelUnion later exposes that list.

**Effort:** Medium. No PixelUnion server change.

---

## 15. Group by Year

**Original request:** add an option to group by Year. Confirmed place: **Settings > Photo Grid > Group by**.

**Status:** Implementation is in the app. Settings > Photo Grid > Group by offers Month + day, Month, and Year. **Local.**

**Current state**

- Settings UI: [`mobile/lib/widgets/settings/asset_list_settings/asset_list_group_settings.dart`](mobile/lib/widgets/settings/asset_list_settings/asset_list_group_settings.dart).
- Choices: **Month + day** (`GroupAssetsBy.day`), **Month** (`GroupAssetsBy.month`), and **Year** (`GroupAssetsBy.year`).
- Enum: [`mobile/lib/domain/models/timeline.model.dart`](mobile/lib/domain/models/timeline.model.dart) has `day`, `month`, `auto`, `none`, and `year`.
- Bucket SQL handles day (`group_by = 0`), month (`group_by = 1`), and year (`group_by = 4`) in [`mobile/lib/data/db/main/query/merged_asset.drift`](mobile/lib/data/db/main/query/merged_asset.drift) and [`mobile/lib/infrastructure/repositories/timeline.repository.dart`](mobile/lib/infrastructure/repositories/timeline.repository.dart).
- Headers know year / month / day / month+day ([`mobile/lib/presentation/widgets/timeline/header.widget.dart`](mobile/lib/presentation/widgets/timeline/header.widget.dart)). Year headers use the same bulk-select affordance as month headers.
- `i18n/en.json` already has `"year": "Year"`.

**How to implement**

1. Add **Year** as a third radio option in Settings > Photo Grid > Group by.
2. Append `GroupAssetsBy.year` so existing `day = 0` and `month = 1` indexes stay valid for [`mergedBucket`](mobile/lib/data/db/main/query/merged_asset.drift).
3. Bucket photos by calendar year (`YYYY`) on the main timeline and the other timelines that already honor this setting.
4. Show a year header, with the same bulk-select affordance as month headers.
5. Persist the choice with the existing `timelineGroupAssetsBy` setting.

**Effort:** Medium. No server change.

---

## 16. Source folder and target album

**Original request:** when saving a local folder to an album, define a source and a target. Example: phone folder `Christmas` must go to album `Happy Christmas!`.

**Status:** Implementation is in the app. After picking a local folder, the user can choose an existing album or create one with another name. The mapping is stored on `linkedRemoteAlbumId`. Changing the target moves that folder’s already uploaded photos. Device retest of this mapping is still useful. **Local / Existing API.** Extends existing item 11 without changing that number.

**Current state**

- In-app flow: [`mobile/lib/presentation/pages/folder_album.page.dart`](mobile/lib/presentation/pages/folder_album.page.dart) and [`mobile/lib/domain/services/folder_album.service.dart`](mobile/lib/domain/services/folder_album.service.dart).
- The user picks a local folder, then a target album: an existing album they own or can edit, or a new album with a chosen name.
- Default: keep the current link if one exists; otherwise use or create an album named after the folder.
- [`SyncLinkedAlbumService.ensureLinkedRemoteAlbum`](mobile/lib/domain/services/sync_linked_album.service.dart) can link by explicit album id, including when the names differ, and can replace a previous link.
- If the folder is already linked, the picker shows the current target. Changing it adds this folder’s uploaded photos to the new album and removes them from the old one. Photos that are not in the folder stay put. The old album is not deleted.
- Backup album sync still matches unlinked folders by the local folder name ([`_handleUnlinkedAlbum`](mobile/lib/domain/services/sync_linked_album.service.dart)). Once this flow stores a link, later backup sync follows that mapping.
- The link field is `LocalAlbum.linkedRemoteAlbumId`.

**How to implement**

1. After choosing the source folder, let the user choose the target: an existing remote album, or a new album with a chosen name.
2. Example: source `Christmas` on the phone, target `Happy Christmas!` on the server.
3. Store the mapping on the local album with `linkedRemoteAlbumId`. Later uploads from that folder go to the same target, even when the names differ.
4. If the folder is already linked, show the current target and allow changing it.
5. Keep the current default: if the user does not pick another target, use or create an album with the folder name.

**Effort:** Small to medium. No server change.

---

## 17. Subalbums

**Original request:** having the ability to have subalbums. Low priority.

**Status:** Naming workaround is in the app. Access inheritance stays **WIP** and must not cascade. **Workaround.** Immich albums stay a flat list. Nested albums are ordinary albums whose server names use `{parent} > {album}`. True nested albums still need a PixelUnion/Immich server change.

**Current state**

- There is no parent/child album field in Immich. Albums are independent.
- Official web, PC, and PixelUnion apps still show one full album name per album.
- The family Android app groups children under the parent: tap `{parent}`, then tap `{album}`. Nested children are hidden on the Albums tab when their parent is visible. Search and add-to-album pickers still list every album with the full server name.
- Opening a parent shows its own photos and its direct child albums. A nested album title shows the leaf name. **Create subalbum** stores `{parent} > {leaf}` and does not copy parent sharing or roles.
- Renaming a nested album edits the leaf only. Renaming a parent rewrites descendant prefixes for albums the current user can update. Deleting a parent does not delete children; those children appear as orphans on the top-level list.
- Access inheritance stays independent. Sharing a parent does **not** share children.

**How it looks**

- On the server, and in official apps: the child album name is `{parent} > {album}`. Example: parent `Vacances`, child `Vacances > Plage`.
- On the family Android app: tap `{parent}`, then tap `{album}`. The app hides the `{parent} > ` prefix and shows the nested albums inside the parent.
- Changing a parent album’s settings, such as who has access, does **not** change the children. Access inheritance is still **WIP** and needs more thought before any cascade is built.

**How it was implemented**

1. Keep each subalbum as a normal Immich album whose server name uses `{parent} > {album}`.
2. In the family Android app, group albums whose names start with `{parent} > ` under that parent.
3. Opening a parent shows its direct photos and its child albums. Tapping a child opens that album.
4. Official apps keep showing the full server names, so the hierarchy stays readable outside this app.
5. Do not copy parent sharing, roles, or other settings onto children.

**Effort:** Medium. True nested albums remain **Server** and blocked.

---

## 18. Link recognized people

**Original request:** Link a recognized person to its name on the server, its contact on the phone, and its Geneanet id, so the app can auto-fill birthdays, show a family tree, and similar features. Not necessary, but cool to consider. An earlier follow-up asked to automatically share that person’s photos with them. That photo share is now item 19: create an automatic album from a Search filtered to that identified person, then share the album.

**Status:** Later. Not necessary. **Local / Existing API.** Do not implement now.

**Current state**

- A recognized person already has a name and optional birthday on the PixelUnion/Immich server. People views already list the photos in which that person appears.
- The Android app does not link that person to a phone contact, a Geneanet profile, or a PixelUnion/Immich user account. Immich people have no stored mapping to a server user.
- Genealogy / Geneanet tree view is already listed as a later idea.
- Item 19 automatic albums plus existing album sharing cover sharing that person’s photos.

**How it could look**

1. On a recognized person, add **Link to**.
2. Link that person to one or more of:
   - the name already stored on the server
   - a contact on the phone
   - a Geneanet id
   - a PixelUnion/Immich user account on the same instance
3. Once linked, later features can use that identity, for example:
   - auto-fill the birthday from the phone contact or Geneanet
   - show the family tree from Geneanet
   - open the matching phone contact from the person page

**How to implement later**

1. Keep the mapping on the device. Do not add a PixelUnion server table.
2. Ask for contacts permission only when the user chooses a phone contact.
3. Store the Geneanet id with the local person mapping. Fetch tree data only if a later tree view is built.
4. Prefill `birthDate` only after the user confirms, using the existing people update API.
5. Treat this as optional polish after the necessary family features.

**Effort:** Medium to large, depending on Geneanet access and the tree view. No PixelUnion server change for a local identity mapping. Do not implement now.

---

## 19. Automatic albums

**Original request:** Automatic albums. Use search, combine any filters accessible through search, then next to "select all", have a button "add to automatic album" or shorter "auto album" (a wand could be a great icon). Follow-up: list every auto album on the Albums tab; change the filters of an existing auto album; when the Search wand creates an auto album, also offer to replace the filters of an existing auto album; optionally keep photos the user adds by hand, while matching photos are still added automatically.

**Status:** Implementation is in the app. Search results show a wand **Auto album** next to **Select all**. The Albums tab has an **Auto albums** filter. An auto album can change filters and optionally keep photos added by hand. Membership syncs locally on this phone. Device retest is still needed. Remaining: auto-album records stay local to this phone; CLIP keeps a ranked Search page when structured filters apply; manual extras and excludes stay local; companion hiding can hide a companion auto album when the parent is also visible; **Change filters** has no Cancel. **Local / Existing API.**

**Device test:** This item was a Missing proposal. The client flow is now in the app. Device retest is still needed.

This is the general automatic album. Item 18’s earlier person auto-album is a specific use of this feature: Search photos where one identified person appears, create an automatic album from that Search, and share that album with that person using existing album sharing. Item 18 stays later linking of a recognized person to a name, phone contact, Geneanet id, or PixelUnion user.

**Current state**

- Search already combines the filters on [`mobile/lib/presentation/pages/search/search.page.dart`](mobile/lib/presentation/pages/search/search.page.dart): people, albums, **Shared with**, **I am**, location, tags, camera, date, media type, star rating, display options (favorites / archive / not in any album), plus text search by context, filename, description, or OCR. The current [`SearchFilter`](mobile/lib/models/search/search_filter.model.dart) is the saved query this feature keeps.
- Search results render through [`Timeline`](mobile/lib/presentation/widgets/timeline/timeline.widget.dart) with `TimelineOrigin.search` and `appBar: null`. On that result view, **Auto album** (wand) sits next to **Select all** ([`mobile/lib/presentation/widgets/search/auto_album_timeline_button.widget.dart`](mobile/lib/presentation/widgets/search/auto_album_timeline_button.widget.dart)). The wand offers create a new auto album or replace the filters of an existing one. Create loads remaining Search pages, same as Select all.
- After photos are selected, the Search result sheet still offers a one-time **Add to album** / **Create new album**. That copies the current selection into a normal album. An automatic album is the saved Search that keeps updating.
- The Albums tab is [`AlbumsPage`](mobile/lib/presentation/pages/album.page.dart). [`AlbumSelector`](mobile/lib/presentation/widgets/album/album_selector.widget.dart) filters that list with **All**, **Shared with**, **I am**, and **Auto albums**. Auto album tiles show the wand. Opening an auto album shows saved filters on [`AutoAlbumBanner`](mobile/lib/presentation/widgets/album/auto_album_banner.widget.dart). Album options also show **Change filters** and **Also keep photos I add**.
- **Change filters** opens Search with the saved filters and a Save filters action. There is no Cancel control to leave that edit without saving.
- Auto-album records live in local `Store` on this phone ([`mobile/lib/infrastructure/repositories/auto_album.repository.dart`](mobile/lib/infrastructure/repositories/auto_album.repository.dart)). Manual extras and manual excludes are stored only in those local records. Another phone, or official apps, see a normal album whose membership last changed when this family client synced.
- CLIP / context Search with structured filters such as **Shared with**, **I am**, exclude, or only-this-person keeps one ranked page of up to 1000 results ([`mobile/lib/domain/services/search.service.dart`](mobile/lib/domain/services/search.service.dart)). An auto album from that Search can only keep that ranked set. A CLIP-only query without those structured filters can still use older smart-search pages.
- The Albums tab hides a companion album when its parent is also in the current list. If both the parent and its companion are auto albums, the **Auto albums** filter can hide the companion auto album because the parent is also visible.
- Sync runs when the family app starts, resumes, refreshes Albums, or opens an auto album ([`mobile/lib/pages/common/tab_shell.page.dart`](mobile/lib/pages/common/tab_shell.page.dart), [`mobile/lib/providers/app_life_cycle.provider.dart`](mobile/lib/providers/app_life_cycle.provider.dart)).
- Immich albums have no saved-search or live-query field ([`server/src/schema/tables/album.table.ts`](server/src/schema/tables/album.table.ts)). `POST /api/albums` creates a normal album. Membership is only the assets currently in the album.
- Web Search keeps up to five recent text terms in memory ([`web/src/lib/stores/search.svelte.ts`](web/src/lib/stores/search.svelte.ts)); that history is not a persisted filter combination and is not an album.
- Immich CLIP **Smart Search** is text/context search, not a smart album.
- This v3.4.3 repo includes user **Workflows** and core-plugin templates labeled **Smart album** (screenshots, missing timezone, location, receipts) ([`packages/plugin-core/manifest.json`](packages/plugin-core/manifest.json), [`web/src/lib/modals/WorkflowTemplatePickerModal.svelte`](web/src/lib/modals/WorkflowTemplatePickerModal.svelte)). Those workflows run on later asset events (create, metadata, OCR, tagged), add matching assets to a normal album, and do not remove assets that stop matching. They cannot express the full Search filter combination: people include/exclude, album AND, favorites, **Shared with**, **I am**, and the other Search chips. The person-recognized trigger is still commented out. The family Android app has no workflows UI. Do not depend on workflows or extra hosted jobs for this feature. Whether every hosted PixelUnion account exposes the web Workflows page is unconfirmed from this repo alone.
- PixelUnion’s albums help page mentions automatic grouping by faces, places, and dates as “albums intelligents”; in this app that grouping is the People / places / timeline views, not a Search-filter album ([https://pixelunion.eu/fr/help/immich/albums/](https://pixelunion.eu/fr/help/immich/albums/)).
- PixelUnion and Immich still do **not** keep a saved Search as a live automatic album on the server. This app keeps that Search locally and updates a normal album.

**How it should look**

1. The user builds a Search by combining any filters already available on Search.
2. On that result view, next to **Select all**, add a button labeled **Add to automatic album**, or shorter **Auto album**. Preferred icon: a wand.
3. The wand then offers two choices:
   - create a **new** auto album, with a name
   - **replace the filters** of an existing auto album with the current Search filters
4. A new auto album is filled with the current matching photos, after loading every remaining Search page, the same way Select all already does.
5. The album stays tied to that saved Search/filter combination. Later photos that match the same filters are added automatically.
6. Creating a normal album from the current Search results, or from Select all, stays a one-time copy. An automatic album is the saved Search that keeps updating.
7. On the **Albums** tab, the user can see every auto album. Add an **Auto albums** filter next to the existing **All** / **Shared with** / **I am** buttons, and mark those album tiles with the wand. Opening an auto album shows its saved filters.
8. From an auto album, the user can change the associated filters. Open Search with those filters, edit them, then save the new combination back onto that album. Replacing filters from the Search wand does the same thing in the other direction.
9. Manual extras are an option on each auto album, for example **Also keep photos I add**. When the option is off, the album follows the saved Search. When the option is on, matching photos are still added automatically, and photos the owner or an editor adds by hand stay in the album even if they do not match.
10. Person use case: Search photos where one identified person appears, for example with the people filter or **Only this person**, then create an automatic album from that Search. Share that album with the matching PixelUnion user through existing album sharing (`PUT /api/albums/{id}/users`). New photos of that person join the same shared album. Face matches can be wrong, and a shared photo is shared in full, including other people in it.

**How to implement**

1. Store each auto album locally, keyed to the Immich album id: the saved `SearchFilter`, whether manual extras are allowed, and the asset ids the user added or removed by hand. Do not add a PixelUnion server table or album field.
2. Create a normal Immich album with existing album APIs: `POST /api/albums`, then `PUT /api/albums/{id}/assets` for matches ([`mobile/lib/repositories/album_api_repository.dart`](mobile/lib/repositories/album_api_repository.dart), [`mobile/lib/domain/services/remote_album.service.dart`](mobile/lib/domain/services/remote_album.service.dart)). Replacing filters keeps the same album, name, and sharing, and only swaps the local `SearchFilter`.
3. Re-run the saved Search with the existing Search APIs already used by mobile: `POST /api/search/metadata` with structured `filter`, and `POST /api/search/smart` when the saved query is context/CLIP search ([`mobile/lib/infrastructure/repositories/search_api.repository.dart`](mobile/lib/infrastructure/repositories/search_api.repository.dart)). Page through metadata results. Smart/context search has no cursor in this Immich version and returns a ranked page, so a CLIP automatic album can only keep that ranked set.
4. Keep membership in sync with a **local watcher/job** on the phone: when the family app can run, re-search and update the album. Official web, PC, and PixelUnion apps still see a normal album. Membership updates when this family client syncs, not because the hosted server stores the Search.
5. Existing APIs are enough for that client-driven design. A server-side live album that stays current with no family-app job would need a PixelUnion/Immich server change, because albums cannot store a saved Search. Do not add server routes. Do not depend on workflows.
6. On [`AlbumsPage`](mobile/lib/presentation/pages/album.page.dart), add the **Auto albums** list filter in [`AlbumSelector`](mobile/lib/presentation/widgets/album/album_selector.widget.dart), using the local auto-album ids. On the album page and album options, show the saved filters and a **Change filters** action that opens Search through `searchPreFilterProvider`.
7. After creating a person-filter automatic album, the user can share it with existing album-user APIs. Item 18 linking can later help pick the matching PixelUnion user. Sharing uses the existing album-user picker now.

**Manual extras option**

Immich albums only store the current asset list. They cannot tell an auto-added photo from a photo added by hand. Keep that distinction on the phone.

Sync rule:

1. Run the saved Search and collect matching asset ids.
2. Add every match that is not already in the album, and that the user has not removed by hand.
3. For each album photo that no longer matches:
   - if **Also keep photos I add** is on, and that photo is in the local manual-add set, keep it
   - otherwise remove it with `DELETE /api/albums/{id}/assets`
4. When the owner or an editor uses **Add photos** on [`RemoteAlbumPage`](mobile/lib/presentation/pages/remote_album.page.dart), or **Add to album** from another view, record those ids as manual adds if the option is on.
5. If the user removes a photo that still matches, record that id as a manual exclude so the next sync does not put it back. Adding it again clears the exclude.
6. Changing or replacing filters re-runs this same sync. Manual extras stay when the option is on. Manual excludes stay until the user adds those photos again.
7. If the option is turned off later, drop the manual-add set and remove extras that do not match. Ask for confirmation first.

Default for a new auto album: option off, album follows the saved Search. The user can turn **Also keep photos I add** on when creating the album or later in album options.

**Effort:** Medium. No PixelUnion server change for a local saved Search plus existing search, album add/remove, and album-share APIs.

---

## Blocked on PixelUnion (need a server change)

These stay documented and unimplemented unless the family later self-hosts a server this fork can change.

| Item                           | Why it is blocked                                                                     | Local substitute                                                                                    |
| ------------------------------ | ------------------------------------------------------------------------------------- | --------------------------------------------------------------------------------------------------- |
| Viewer light                   | No fourth album role                                                                  | Not needed. Share the companion favorites album instead                                             |
| Full DigiKam write/search      | Immich stores/searches only a subset; hosted users cannot run sidecar filesystem jobs | Not a priority. Save only fields `PUT /assets` and tags already support                             |
| External-library folder import | `/api/libraries` is blocked                                                           | In-app create album from a selected local folder, after upload through the normal album API         |
| Nested albums                  | Immich albums have no parent/child field                                              | Done: name children `{parent} > {album}` on the server; family app shows tap parent, then tap album |

Displaying and setting the existing **owner / editor / viewer** roles is **not** blocked. Favorites-only sharing, filename-date repair, and folder-to-album are **local**.

---

## Later ideas (do not implement now)

### DigiKam cross-compatibility

**Original request:** Compatibilité avec Digikam

**Status:** Later / low priority.

Possible future work, not for now:

- Round-trip extra DigiKam/IPTC fields through downloaded originals.
- Delete the old asset and upload a rewritten file. That creates a new asset id.

Until then, keep Immich API metadata edits and filename-date repair.

### Genealogy

**Original request:** Avoir l'arbre généalogique relié (Geneanet par ex), notamment pour les dates de naissance + avoir la vue arbre

**Status:** Later. See item 18 for linking a recognized person to a Geneanet id. Sharing that person’s photos is item 19: an automatic album from a Search filtered to that person, then share the album.

Possible future local design, not for now:

- Store a family-tree mapping on the device or in a small companion file.
- Match Immich people to Geneanet profiles.
- Prefill person birthdays from the tree (`birthDate` already exists on people).
- Add a tree view in the Android app.

This needs a data model and an external genealogy source. It is not a small UI change.

### Calendar

**Original request:** Avoir le calendrier relié

**Status:** Later.

Possible future local design, not for now:

- Read the phone calendar.
- Link events to photos by date/place.
- Show “photos from this event” in the Android app.

No server change is required for a read-only calendar overlay, but it is out of scope until the items above are done.

### Subalbums

**Original request:** having the ability to have subalbums

**Status:** Naming workaround is in the app. See item 17. Access inheritance stays WIP and must not cascade.

Keep the `{parent} > {album}` server names and the family-app tap-through. Do not auto-apply parent access changes to children.

---

## Suggested build order after this document

1. Album access on photo details and album list; album-list access filters; show owner/editor/viewer.
2. Select all in a view.
3. Face profile photo and merge on Android.
4. Combined search filters, then exclude / only-this / no-person filters.
5. Companion albums, favorites-only sharing, and the one-time naming setting.
6. In-app filename-date scan with pattern confirmation before any write.
7. Expand the metadata editor for fields existing APIs can save.
8. In-app create album from a selected local folder.
9. DigiKam file rewrite, genealogy, and calendar stay later.
10. Sort by on On this device.
11. Switch between PixelUnion servers.
12. Group by Year.
13. Source folder and target album.
14. Subalbums via `{parent} > {album}` names.
15. Device-test follow-ups are in the app: Photos-tab access overlay, featured photo picker and photo **Set as profile picture**, album filters All / Shared with / I am, Search **Shared with** / **I am**, background folder-to-album upload, **Import as album** on On this device, Folders Select all, auto-merge when a chosen person name already exists, and On this device sort. Device retest of those follow-ups is still needed.
16. Item 8 implementation is in the app: role picker, change editor/viewer, favorites-only companion albums, and the naming setting. Item 17 access inheritance stays WIP and does not cascade. Device retest of item 8 is still needed.
17. Item 18, linking recognized people, stays later and is not necessary. Photo sharing for an identified person belongs to item 19.
18. Item 19 implementation is in the app: automatic albums tied to a saved Search, wand **Auto album** next to **Select all**, Auto albums filter on the Albums tab, change filters, replace filters from the Search wand, and **Also keep photos I add**. Membership updates with a local job on this phone. Remaining limits are listed under item 19. Device retest is still needed. Item 12 stays later.

## Out of scope until explicitly requested

- Changing PixelUnion or Immich server code
- DigiKam cross-compatibility and delete-and-reupload of rewritten originals
- Geneanet / tree view, and linking recognized people to a server name, phone contact, Geneanet id, or PixelUnion user
- Calendar linking
- Publishing to the Play Store
- Implementing the features in this documentation step
