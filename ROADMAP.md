# Family Android roadmap

This fork is a family Android client on top of PixelUnion’s Immich fork. The app talks to **PixelUnion hosted** servers. Implementation stays **local / client-side**, or uses **existing Immich APIs**. PixelUnion cannot be patched from this repo.

Updates flow:

```text
Immich  →  PixelUnion (`pixelunion` remote)  →  this fork (`origin`)
```

Keep family changes small so PixelUnion merges stay manageable. Prefer new files and small hooks over rewriting Immich screens.

**Latest device test:** 2027-01-01. Those observations are requested changes. They are not implemented in this documentation step.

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
6. Make the UX simple and coherent. Similar features share one control.

## Priority order (easiest first)

1. Show album membership and album access on a photo; show access and roles on albums.
2. Select all photos in the current view.
3. Face profile photo through **Set as**, and merge on Android. Drop **Select featured photo**.
4. One shared filter system on Search, album views, people views, places views, favorites view, and the album list.
5. Show and set owner / editor / viewer on mobile.
6. Favorites-only sharing with companion albums. Changing the naming convention asks whether to rename current albums.
7. In-app filename date repair, with the same photo grid as the rest of the app, and pattern buttons for YY, YYYY, DD, MM, HH, and the second MM.
8. Metadata editor for fields the existing Immich APIs can save.
9. Albums as the organization unit: local-folder import or sync, filter rules, and adding photos by hand. Album options live in a hidden description block.
10. Later / low priority: DigiKam cross-compatibility, genealogy, calendar.
11. Sort by on On this device, Library > People, and Library > Places.
12. Switch between PixelUnion servers, and add or remove accessible servers by hand.
13. Group by Year.
14. Subalbums via `{parent} > {album}` names, nested to any depth. If no album exists whose name is the parent, create that parent album automatically. On the album list, an album with subalbums shows the subalbum count after the item count and before the ownership label.
15. Later / not necessary: link recognized people to a server name, a phone contact, a Geneanet id, and a PixelUnion user.
16. Settings What's new: two tabs, PixelUnion and PU Family. The PU Family tab lists every family feature added on top of PixelUnion.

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

**Status:** Implementation is in the app. **Select featured photo** is gone. On an opened photo, **Set as** offers **Set as my profile picture**, **Set as album cover** when that photo is opened from an album, then the faces of people in the photo. Picking a person opens the crop tool on that face, then OK. Device retest is still needed. Remaining: until the app restarts, avatars show the full chosen photo thumbnail, not the later cropped face; that preview is in-memory; the server still returns 400 if the photo has no usable face. **Existing API.**

**Device test:** Earlier follow-up asked for a working picker, a photo-level **Set as profile picture**, and a faster update without error toasts. Those points were put in the app. Device retest of that earlier flow is still needed.

**Latest device test (2027-01-01):** When doing **Select featured photo** from a person's view, there is a bug: a photo cannot be clicked to select one. The picker may be fixed, but the chosen path is to drop that feature. The only way is to go on a photo, then **Set as**, then select the person, then select the area of the photo with the resize tool, which should default to the person's face, then click OK. Call the action **Set as**. Choices: **Set as my profile picture**, then **Set as album cover** if that option is needed, then the faces of other people in the photo that can be clicked.

**Current state**

- Person options no longer include **Select featured photo**. The person-page photo picker is removed.
- Photo three-dots **Set as** opens a sheet ([`mobile/lib/presentation/actions/set_profile_picture.action.dart`](mobile/lib/presentation/actions/set_profile_picture.action.dart), [`mobile/lib/presentation/widgets/people/profile_picture_target_sheet.widget.dart`](mobile/lib/presentation/widgets/people/profile_picture_target_sheet.widget.dart)).
- The sheet offers **Set as my profile picture**, **Set as album cover** when the photo was opened from an album, then the faces of people in that photo.
- After a person is picked, the crop tool opens on that photo and defaults to that person’s face ([`mobile/lib/presentation/pages/profile/profile_picture_crop.page.dart`](mobile/lib/presentation/pages/profile/profile_picture_crop.page.dart), [`mobile/lib/utils/face_crop.dart`](mobile/lib/utils/face_crop.dart)). OK saves with the remote asset id ([`mobile/lib/utils/person_avatar.dart`](mobile/lib/utils/person_avatar.dart)).
- [`PersonApiRepository.update`](mobile/lib/data/server/person.dart) sends `featureFaceAssetId`. A 2xx is treated as success even when the response body cannot be parsed. Local person rows are cache-busted after the save.
- After a save, [`personFeaturedPreviewProvider`](mobile/lib/data/store/person.dart) keeps an in-memory asset-id preview. [`PersonCircleAvatar`](mobile/lib/presentation/widgets/people/person_circle_avatar.widget.dart) then shows that photo’s thumbnail immediately.
- Remaining: that preview lives only in memory and uses the full chosen photo thumbnail. After restart, avatars go back to `/people/{id}/thumbnail` once the server crop exists. PixelUnion still rejects a featured photo with `Invalid assetId for feature face or asset is offline` (HTTP 400) when the photo has no usable face for that person. The client still shows that rejection as an error, which is correct.

**How it should look**

1. Drop **Select featured photo**. Do not keep a separate person-page photo picker.
2. Open a photo, then choose **Set as**.
3. **Set as** offers:
   - **Set as my profile picture**
   - **Set as album cover**, if that option is needed
   - the faces of other people in the photo, which can be clicked
4. After picking a person, the crop/resize tool opens, defaulting to that person's face, then OK.

**How to implement**

1. Remove the person-page **Select featured photo** entry.
2. Rename the photo action to **Set as**, and list the choices above.
3. After a person is picked, open the existing crop/resize tool on that photo, with the crop defaulting to that person's face.
4. Call `PUT /api/people/{id}` with `featureFaceAssetId` for a person, or the existing user-avatar path for **Set as my profile picture**.
5. Refresh the local person row so the new thumbnail shows immediately.

**Effort:** Small to medium. No server change.

**Follow-up after device test**

1. Fix **Select featured photo** so it lists that person’s photos.
2. On a photo with identified people, add **Set as profile picture** in the three-dots menu.
3. If the photo has several people, let the user pick one of those people only.
4. Keep a separate choice to set the signed-in user’s own profile picture.

Latest follow-up: drop the picker. Use **Set as** on an opened photo, then the crop/resize tool.

---

## 4. Merge several recognized faces

**Original request:** Fusionner plusieurs visages reconnus

**Status:** Implementation is in the app. Person page can merge selected faces with `POST /api/people/merge`. Merge is capped at 5 people. Naming a person whose name already exists proposes merging into that existing person. After a successful merge, a 2xx is treated as success even when the person or merge body cannot be parsed, local faces move onto the surviving person, and the person page opens that surviving person instead of an empty timeline. Device retest is still needed. **Existing API.**

**Device test:** Earlier note: not tested yet, with a follow-up to propose a merge when a chosen name already exists. Auto-merge is now in the app. Device retest is still needed.

**Latest device test (2027-01-01):** "Even tho the merge is working, I still get \"error occured\" and I see \"0 photos\"". Merge itself works. The error message plus the 0 photos display is now addressed in code. Device retest is still needed.

**Current state**

- Person options include **Merge** ([`mobile/lib/presentation/widgets/people/person_option_sheet.widget.dart`](mobile/lib/presentation/widgets/people/person_option_sheet.widget.dart), [`mobile/lib/presentation/pages/person_merge.page.dart`](mobile/lib/presentation/pages/person_merge.page.dart)).
- Merge is capped at 5 people. API: `POST /api/people/merge`.
- [`PersonApiRepository.merge`](mobile/lib/data/server/person.dart) treats a 2xx as success even when the body is missing or unexpected, including a generated-client parse error after the server already merged.
- [`PersonApiRepository.get`](mobile/lib/data/server/person.dart) reads the surviving person after merge even when sharing arrays or other generated fields are missing.
- After merge, local faces move onto the target person, the target keeps its existing name if the refresh body is incomplete, and [`PersonPage`](mobile/lib/presentation/pages/person.page.dart) opens the surviving person so the timeline is not left on a deleted person with 0 photos.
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

## 5. Shared filters

This section merges items 5, 6, and 7, plus the filter tweaks from the 2027-01-01 notes on items 11, 16, 18, and 19. Items 6 and 7 stay as pointers to this section.

**Original requests**

- Item 5: Dans la liste des albums, voir qui y a accès, et pouvoir filtrer par accès cette même liste
- Item 6: Combiner des filtres : 1 album + 1 autre album + les favs + 1 personne
- Item 7: Pouvoir exclure, pouvoir dire 'seulement ça' (pour 1 personne, donc exclure les autres) ; pouvoir tout exclure et donc avoir les photos sans personne

**Status:** Implementation is in the app. Search, album views, people views, places views, and favorites view share one filter system. The current view pre-sets its own filter, and the other filters stay available. Star rating uses stars with `-` / `=` / `+`. Favorites live in Star rating, In an album lives in Albums, and In archive lives in Date. **Shared with** and **I am** have include/exclude on the album list and on every photo view that has filters. Device retest is still needed. **Existing API / Local.**

**Device test**

- Item 5: Access display was good. Follow-up asked for **All** / **Shared with** / **I am**. Those buttons are now in the app. Device retest is still needed.
- Item 6: Earlier pass was brilliant. Follow-up asked for Search **Shared with** and **I am**. Those filters are now in the app. Device retest is still needed.
- Item 7: Awesome.

**Latest device test (2027-01-01):** Filters are great and really useful. Add them in album views, people views, places views, and favorites view. Same filters, but one is already set by default. Example: Albums > "My album" shows photos from this album only, plus the other filters. Star rating must be stars, not numbers; not Include/Exclude, but `-` / `=` / `+`, and several of those can be selected together, such as `+` and `=`. In Star rating, put Favorites include/exclude. This replaces Display options > Favorites. In Albums, put In an album include/exclude. This replaces the one in Display options. Put In archive include/exclude in the Date filter. **Shared with** and **I am** must also have include/exclude. Put this both in album list view, and everywhere else there are filters, not just in Search.

**Current state**

- Album page shows shared-user avatars ([`mobile/lib/widgets/album/remote_album_shared_user_icons.dart`](mobile/lib/widgets/album/remote_album_shared_user_icons.dart)).
- Album options lists names, emails, and roles ([`mobile/lib/presentation/pages/album_options.page.dart`](mobile/lib/presentation/pages/album_options.page.dart)).
- Album list tiles and grid cards show access avatars and roles ([`mobile/lib/presentation/widgets/album/album_tile.dart`](mobile/lib/presentation/widgets/album/album_tile.dart), [`mobile/lib/presentation/widgets/album/album_selector.widget.dart`](mobile/lib/presentation/widgets/album/album_selector.widget.dart)).
- Albums-tab filters are **All**, **Shared with**, and **I am**. **Shared with** opens me plus the people list. **I am** opens owner, editor, or viewer. The same query uses local `remoteAlbumUser`. Those two access filters have include/exclude.
- Companion albums stay hidden on the Albums tab when their parent is visible. Item 11 covers Auto / Sync on the album list.
- Mobile Search combines people, albums, favorites, tags, dates, location, camera, media type, star rating, **Shared with**, and **I am** ([`mobile/lib/models/search/search_filter.model.dart`](mobile/lib/models/search/search_filter.model.dart), [`mobile/lib/presentation/pages/search/search.page.dart`](mobile/lib/presentation/pages/search/search.page.dart)).
- Search pickers have an Include / Exclude switch. Selected people keep their mode, so include and exclude can mix. “Only this person” includes that person and excludes every other known person. “Photos with no person” sends `hasPeople: { eq: false }`.
- Star rating uses stars and `-` / `=` / `+`, and several of those can be selected together. Favorites include/exclude lives in Star rating. In an album include/exclude lives in Albums. In archive include/exclude lives in Date. Display options is gone.
- Metadata Search sends structured `filter`. Included albums use `albumIds.all`. Access filters first resolve matching album ids from local `remoteAlbumUser`, then restrict Search to those albums ([`mobile/lib/domain/services/search.service.dart`](mobile/lib/domain/services/search.service.dart), [`mobile/lib/models/search/structured_search_filter.dart`](mobile/lib/models/search/structured_search_filter.dart)).
- If the Search is only **Shared with** / **I am**, the app can load matching photos from the local database.
- Album views, people views, places views, and favorites view offer the same filter chips. Opening Albums > an album pre-sets that album. A person view pre-sets that person. A place view pre-sets that place. Favorites view pre-sets Favorites. Extra filters then apply on the current view.
- CLIP / context Search still has the ranked-page limit described in item 11.

**How it should look**

1. One shared filter system. The same filters appear on Search, album views, people views, places views, and favorites view.
2. The current view pre-sets its own filter. The other filters stay available. Example: open Albums > "My album", see photos from this album only, and still use the other filters.
3. Keep person include/exclude, only-this-person, and photos with no person.
4. Star rating uses stars, not numbers. The choices are `-` / `=` / `+`, and several of those can be selected together.
5. Favorites include/exclude lives in Star rating. This replaces Display options > Favorites.
6. In an album include/exclude lives in Albums. This replaces that Display options control.
7. In archive include/exclude lives in the Date filter.
8. **Shared with** and **I am** get include/exclude, on the album list and everywhere filters exist.
9. Album list still shows who has access and roles on each album.

**How to implement**

1. Reuse the Search filter chips and `SearchFilter` on album, people, places, and favorites photo views. Pre-set the filter that belongs to the current view.
2. On each album list tile or card, keep member avatars from local `remoteAlbumUser`.
3. Give **Shared with** and **I am** include/exclude on the album list and on every photo view that has filters.
4. Move Favorites include/exclude into Star rating, In an album include/exclude into Albums, and In archive include/exclude into Date. Remove those Display options controls.
5. Change Star rating to stars with `-` / `=` / `+`, and allow several of those to be selected together.
6. Send the combined query with structured `filter` on `POST /api/search/metadata`. Prefer local Drift when the library is fully synced and the current view is already local.
7. Keep existing people include/exclude, only-this-person, and no-person filters.

**Local alternative:** query Drift (`remoteAlbumAsset`, faces, favorites) when the library is fully synced. The Search API is more reliable for large libraries.

**Effort:** Medium. No server change. Roles are already synced. Structured search still depends on PixelUnion’s current Immich version (this fork is v3.4.3).

**Follow-up after device test**

1. Keep only three album-list filter buttons: **All**, **Shared with**, **I am**.
2. **Shared with** asks for me or another person.
3. **I am** asks for owner, editor, or viewer.

Latest follow-up: one shared filter system, with the tweaks above. Album-list Auto / Sync is item 11.

---

## 6. Combined filters: album + another album + favorites + a person

**Status:** Merged into item 5. Search, album views, people views, places views, and favorites view share one filter system. Device retest is still needed.

**Device test:** Earlier pass was brilliant. Follow-up asked for Search **Shared with** and **I am**. Those filters are now in the app. Device retest is still needed.

**Latest device test (2027-01-01):** See item 5.

---

## 7. Exclude a person, “only this person”, photos with no person

**Status:** Merged into item 5. Person include/exclude, only-this-person, and photos with no person stay on the shared filter system, including album, people, places, and favorites views. Device retest is still needed.

**Device test:** Awesome.

**Latest device test (2027-01-01):** See item 5.

---

## 8. Share only album favorites; roles editor / viewer / owner

**Original request:** Option pour ne partager que les favoris de l'album quand on partage l'album (je vois pas tout, mais pas les autres) ; donner ça comme accès : éditeur / visionneur / visionneur light / propriétaire

The family flow is: the owner still sees the whole original album; the other person is shared a companion album that contains only that album’s favorites. **Viewer light** is not needed. On the family Android app the owner still sees **one** album. The two server names only show up on PC, web, and official apps.

**Status:** Implementation is in the app for 8a and 8b. Changing the naming convention now asks, before save, whether to rename current albums. If accepted, the new marker is added and the old one is removed. Device retest is still needed. Item 17 access inheritance stays independent and does not cascade. **Local / Existing API.**

**Device test:** Previous note was WIP. Role picker, change role, favorites-only companion albums, and the naming setting are now in the app. Device retest is still needed.

**Latest device test (2027-01-01):** When changing the naming convention in the settings, before it saves, it must prompt the user whether to update the current album names to match the change. Example: the current convention suffixes every favorites album with `" 🤍"`, and the new convention prefixes every original album with `"📀 "`. Then it must rename all the original albums to add the new prefix, and find all albums with `" 🤍"` at the end and drop the suffix. The rename must add the new marker and remove the old one.

### 8a. Show and set owner / editor / viewer

**Status:** Implementation is in the app. Roles show on album options, lists, and photo details. Share lets the owner pick editor or viewer. Album options can change an existing member between editor and viewer. Device retest is still needed. **Local / Existing API.**

- Server roles are already `owner`, `editor`, `viewer` ([`server/src/enum.ts`](server/src/enum.ts)).
- Web can change a member’s role (`updateAlbumUser`).
- Mobile share picker defaults to editor and lets the owner choose editor or viewer ([`mobile/lib/presentation/pages/user_selection.page.dart`](mobile/lib/presentation/pages/user_selection.page.dart)).
- Album options show each member’s role and, for the owner, **Make editor** / **Make viewer** ([`mobile/lib/presentation/pages/album_options.page.dart`](mobile/lib/presentation/pages/album_options.page.dart)). The change uses `PUT /api/albums/{id}/user/{userId}`.

**How to implement:** show the three existing roles on album options and on share; let the owner pick editor or viewer when adding someone; call `PUT /api/albums/{id}/user/{userId}` to change role.

### 8b. Favorites-only share via companion album

**Status:** Implementation is in the app. Share can send the original album or a favorites-only companion album. Naming is a setting. Changing that naming convention asks, before save, whether to rename current albums. If accepted, current albums get the new marker and lose the old one. The family Android album list hides companion albums when the parent is visible. Device retest is still needed. **Local / Existing API.** No server role change. Item 17 stays independent.

- For each family album, the Android app maintains a companion album that holds only that album’s favorites.
- The owner keeps using the original album and sees every photo in it.
- The family Android app shows **one** album. Companion albums stay hidden or grouped there.
- Official web, PC, and PixelUnion apps see both albums as normal albums. The companion is the album that gets shared for favorites-only access.
- Recipients never get a favorites-only view of the original album.

**Naming is a setting**

- Choose which album is marked: the original, or the favorites album.
- Choose prefix or suffix.
- Choose the marker text. Default marker: ` 🤍`.
- Default if the user never opens the setting: keep the original name clean, mark the favorites album. Example: original `Vacances`, companion `Vacances 🤍`.
- After that, renaming a parent album updates the companion name from the same rule.
- Changing the naming convention must ask, before save, whether to rename current albums to the new convention.
- If the user accepts, the rename adds the new marker and removes the old one. Example: old suffix `" 🤍"` on favorites albums, new prefix `"📀 "` on original albums. Rename the original albums to add `"📀 "`, and drop `" 🤍"` from albums that end with it.

**How to implement**

1. Store the naming setting locally. Create or find the companion from that rule, not from a hardcoded suffix.
2. Keep membership in sync: assets that are in the parent album **and** favorited by the owner belong in the companion album; unfavorited or removed assets come out. Favorite flags already live on `remote_asset_entity.isFavorite`.
3. Share the companion album with existing `owner` / `editor` / `viewer` roles through [`mobile/lib/domain/services/remote_album.service.dart`](mobile/lib/domain/services/remote_album.service.dart).
4. Hide or group companion albums in the family Android album list. Official apps still show them under their server names.
5. On share, offer “share all” (original album) or “share favorites only” (the companion album). If the parent album is renamed, rename the companion with the stored naming rule.
6. When the naming convention changes, prompt before save. If the user accepts, rename current albums: add the new marker and remove the old one.

**Effort:** 8a medium. 8b medium. No server change.

**Current state**

- [`CompanionAlbumService`](mobile/lib/domain/services/companion_album.service.dart) creates or finds the companion from the stored naming rule, keeps membership in sync with owner favorites, and renames the companion when the parent is renamed.
- Settings > Albums holds the naming setting: which album is marked, prefix or suffix, and marker text. Default marker: ` 🤍`. Default marks the favorites album ([`mobile/lib/widgets/settings/album_settings/album_favorites_naming_settings.dart`](mobile/lib/widgets/settings/album_settings/album_favorites_naming_settings.dart)). Saving a changed convention asks whether to rename current albums. If the user accepts, [`CompanionAlbumService.applyNamingChange`](mobile/lib/domain/services/companion_album.service.dart) adds the new marker and removes the old one.
- Share offers **Share all** or **Share favorites only**. Favorites-only invites the companion album ([`mobile/lib/presentation/widgets/album/album_share.dart`](mobile/lib/presentation/widgets/album/album_share.dart)).
- The family Android Albums tab, album pickers, and photo **Appears in** hide a companion when its parent is also visible. Official web, PC, and PixelUnion apps still show both server names.
- Album options list favorites-only members under a separate heading when they are shared only on the companion.
- Sharing a parent still does not share subalbums. Access inheritance stays independent and does not cascade.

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
- Search can filter by star rating. Item 5 asks that this filter use stars and `-` / `=` / `+`.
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

**Status:** Implementation is in the app. Pattern and unmatched grid views use the same photo Timeline as the rest of the app, including visible selection. Opening one photo uses the same asset viewer path as the rest of the app. Pattern editing has buttons that insert YY, YYYY, DD, MM, HH, and the second MM at the cursor. Patterns use DD, MM, HH, and the other short tokens. Device retest is still needed. **Local / Existing API.**

**Device test:** Follow-up asked for unmatched review, already-correct hiding, list/grid confirmation, current versus filename dates, and description recording for unmatched photos. That flow is now in the app. Device retest is still needed. Filenames are never renamed.

**Latest device test (2027-01-01):** Grid view is hardly usable because it is not the same component as elsewhere, and selected photos cannot be seen. Opening one photo always hits: `'package: flutter/src/widgets/ framework. dart': Failed assertion: Line 6281 pos 12: "-dependents. Is Empty': is not true`. Pattern editing needs an easy way to add YY, YYYY, DD, MM, HH, and MM. Buttons that insert those tokens at the current position are the easy path. `<day>`, `<month>`, and similar tokens make patterns hard to use, so patterns should use DD, MM, HH, and the other short tokens.

**Date-repair rules**

- Hide already-matching dates. A calendar-date match counts as correct. Time of day is ignored for that match, and those photos are left unchanged.
- Filenames are never renamed.
- Manual unmatched dates are saved in the description.
- The user always controls date and time.
- Pattern review happens on the list/grid screen. The overview has no Accept / Edit / Reject and no Apply button.

**Current state**

- Dates are often missing from metadata but present in the filename. Example: `20261218 photo de mamie` means 18 December 2026.
- Library > **Fix photo dates** scans filenames, assigns each photo to the most specific pattern, and shows simple count cards ([`mobile/lib/presentation/pages/filename_date_repair.page.dart`](mobile/lib/presentation/pages/filename_date_repair.page.dart)).
- The overview has no Accept / Edit / Reject and no Apply button. Opening a pattern shows current date and time, then the filename date when the calendar day differs ([`mobile/lib/presentation/pages/filename_date_pattern_grid.page.dart`](mobile/lib/presentation/pages/filename_date_pattern_grid.page.dart)).
- Pattern and unmatched grid views use the app Timeline, with the same visible selection checkmarks as other photo grids ([`mobile/lib/presentation/widgets/filename_date/filename_date_photo_grid.dart`](mobile/lib/presentation/widgets/filename_date/filename_date_photo_grid.dart)).
- Opening one photo uses [`AssetViewerRoute`](mobile/lib/routing/router.dart), the same viewer path as the rest of the app.
- Pattern editing shows YY, YYYY, DD, MM, HH, and MM buttons that insert those tokens at the cursor ([`mobile/lib/presentation/widgets/filename_date/filename_date_pattern_editor.dart`](mobile/lib/presentation/widgets/filename_date/filename_date_pattern_editor.dart)). Patterns use DD, MM, HH, and the other short tokens.
- Each photo can be opened in the viewer, kept, or written. **Accept all** writes the remaining filename dates on that pattern screen. Already-correct calendar dates are never rewritten. The user always controls date and time.
- Unmatched filenames open a Search-style list/grid. A manual date change writes `dateTimeOriginal` and records the date in the description ([`mobile/lib/domain/filename_date/filename_date_description.dart`](mobile/lib/domain/filename_date/filename_date_description.dart)).
- Reload rescans filenames, descriptions, and local handled ids. Review decisions persist on the device.
- The referenced desktop tool is [FlorianKrauseResearch/Immich-Metadata-Update](https://github.com/FlorianKrauseResearch/Immich-Metadata-Update). It is optional extra help, not the primary path.

**How it should look**

1. Grid view uses the same photo grid as the rest of the app, including visible selection.
2. Opening one photo uses the same viewer path as the rest of the app, without the dependents assertion.
3. Pattern editing has buttons that insert YY, YYYY, DD, MM, HH, and the second MM at the cursor.
4. Patterns use DD, MM, HH, and the other short tokens, rather than `<day>`, `<month>`.
5. Keep the date-repair rules above.

**How to implement**

1. Scan asset filenames for local photos and for already imported remote assets.
2. Detect one or more date patterns. The library may use different patterns for different photo sets. Patterns use DD, MM, HH, and the other short tokens.
3. Show detected patterns and example matches. **Do not change any date until the user confirms.**
4. Use the same photo grid as the rest of the app on the pattern list/grid screen, including visible selection.
5. Let the user keep the current date or use the filename date, and accept, edit, or reject each pattern on the list/grid screen. The user always controls date and time.
6. Write confirmed dates with existing `PUT /api/assets/{id}` `dateTimeOriginal`.
7. Keep unmatched filenames reviewable so the user can set a date, record it in the description, or add a custom pattern. Never rename the file.
8. Hide already-matching dates. Treat a calendar-date match as correct.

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

## 11. Albums as the organization unit

This section merges items 11, 16, and 19, plus the album parts of the 2027-01-01 notes on items 11, 16, 18, and 19. Items 16 and 19 stay as pointers to this section. Filter tweaks live in item 5.

**Original requests**

- Item 11: Importation plus facile — https://pixelunion.eu/fr/blog/immich-folder-album-creator
- Item 16: when saving a local folder to an album, define a source and a target. Example: phone folder `Christmas` must go to album `Happy Christmas!`.
- Item 19: Automatic albums. Use search, combine any filters accessible through search, then next to "select all", have a button "add to automatic album" or shorter "auto album" (a wand could be a great icon).

**Status:** Implementation is in the app. Any album can sync from one or more local folders and can have filter rules. Adding photos by hand is always allowed. Those options live in a hidden album-description block and are edited in album options. The album list shows sync and auto icons, and one button filters All / Auto / Sync. Creating an album with **+** offers settings, sync, and auto after add assets. Folder import keeps syncing, and a local folder can target an album. Device retest is still needed. **Local / Existing API.** The linked desktop tool is the wrong primary tool for hosted PixelUnion.

**Device test**

- Item 11: Earlier pass was good. Background upload and **Import as album** on **On this device** are now in the app. Device retest of those follow-ups is still needed.
- Item 16: Device retest of the source/target mapping is still useful.
- Item 19: This item was a Missing proposal. The client flow is now in the app. Device retest is still needed.

**Latest device test (2027-01-01):** The organization unit in Immich is the album. Photos should enter an album from a local folder, either by importing it or by sync; from a combination of folders, called auto-albums in that note; or by hand, from photos on the server or local photos. The current way is bad. The cloud sync option cannot select where the photos from a local folder go. Folder import is buggy and does not cover syncing. Album options that do not exist on the server should be stored in the album description, in a part hidden from the user of the app, and edited only through album options. Any album can sync from one or more local folders. Any album can have filter rules. An auto album is a normal album, and adding photos by hand is always allowed. The album list should show sync and auto icons, and one button should filter All / Auto / Sync. Creating an album with **+** should offer, after add assets, settings, sync, and auto.

The 2027-01-01 heading listed item 18 with 11, 16, and 19. The body of that note never asks to link a person to a contact, Geneanet id, or PixelUnion user. A person-filter album belongs here. Contact, Geneanet, and PixelUnion-user linking stays item 18.

**Current state**

- PixelUnion’s blog points at [Salvoxia/immich-folder-album-creator](https://github.com/Salvoxia/immich-folder-album-creator). That tool builds albums from an **external library** folder tree mounted on the Immich server. PixelUnion blocks `/api/libraries` ([`server/src/middleware/blocked-route.guard.ts`](server/src/middleware/blocked-route.guard.ts)). folder-album-creator **3.0.0** targets Immich **v4**. This fork is Immich **v3.4.3**.
- In-app folder import: Library quick access, [`FolderAlbumPage`](mobile/lib/presentation/pages/folder_album.page.dart), and [`FolderAlbumJobNotifier`](mobile/lib/providers/infrastructure/folder_album_job.provider.dart). After confirm, the page pops and the job continues in the background with [`FolderAlbumProgressBanner`](mobile/lib/presentation/widgets/album/folder_album_progress_banner.widget.dart) and Cancel.
- **On this device** list rows, the opened local folder timeline, and the list app bar can start **Import as album** ([`mobile/lib/presentation/pages/local_album.page.dart`](mobile/lib/presentation/pages/local_album.page.dart), [`mobile/lib/presentation/pages/local_timeline.page.dart`](mobile/lib/presentation/pages/local_timeline.page.dart)).
- After picking a local folder, the user can choose an existing album or create one with another name. The mapping is stored on `linkedRemoteAlbumId`. Changing the target moves that folder’s already uploaded photos. Example: source `Christmas` on the phone, target `Happy Christmas!` on the server.
- [`SyncLinkedAlbumService`](mobile/lib/domain/services/sync_linked_album.service.dart) can create or reuse a remote album for a local folder without requiring the global `syncAlbums` backup setting, and can link by explicit album id when the names differ.
- Album options store sync folders and filter rules in a hidden description block ([`mobile/lib/domain/utils/album_hidden_description.dart`](mobile/lib/domain/utils/album_hidden_description.dart)). The family app hides that block and edits it only in album options.
- Any album can sync from one or more local folders through [`AlbumFolderSyncService`](mobile/lib/domain/services/album_folder_sync.service.dart). Folder import writes the same sync rule, so later photos from that folder keep joining the album. A local folder can target an album whose name differs from the folder name.
- Any album can have filter rules. An auto album is a normal album. Adding photos by hand is always allowed. Search **Auto album** still creates or replaces those rules.
- Manual extras and manual excludes stay in local `Store` on this phone ([`mobile/lib/infrastructure/repositories/auto_album.repository.dart`](mobile/lib/infrastructure/repositories/auto_album.repository.dart)). Another phone, or official apps, see a normal album whose membership last changed when this family client synced.
- The Albums tab shows sync and auto icons. One button filters **All** / **Auto** / **Sync**. Creating an album with **+** offers settings, sync, and auto after add assets.
- **Change filters** opens Search with the saved filters and a Save filters action. There is no Cancel control to leave that edit without saving.
- CLIP / context Search with structured filters such as **Shared with**, **I am**, exclude, or only-this-person keeps one ranked page of up to 1000 results ([`mobile/lib/domain/services/search.service.dart`](mobile/lib/domain/services/search.service.dart)). An auto album from that Search can only keep that ranked set.
- Immich albums have no saved-search or live-query field ([`server/src/schema/tables/album.table.ts`](server/src/schema/tables/album.table.ts)). `POST /api/albums` creates a normal album. Membership is only the assets currently in the album.
- This v3.4.3 repo includes user **Workflows** and core-plugin templates labeled **Smart album**. Those workflows cannot express the full Search filter combination. Do not depend on workflows or extra hosted jobs.
- PixelUnion and Immich still do **not** keep a saved Search as a live automatic album on the server.

**How it should look**

1. The album is the organization unit.
2. Photos enter an album by local-folder import or sync, by filter rules, or by hand from server or local photos.
3. Any album can sync from one or more local folders. Any album can have filter rules.
4. An auto album is a normal album. Adding photos by hand is always allowed.
5. Store these options in the album description, in a block the family app hides from the user and edits only through album options.
6. Hidden description examples:
   - album that automatically imports photos from local folders Camera and Mes photos: `--- sync : "Camera", "Mes photos" ---`
   - auto album of photos with Papa and without Mama: `--- person : include "Papa", exclude "Mama" ---`
   - auto album made of favorites of the album Family:

     ```text
     --- favorites ---
     --- album : "Family" ---
     ```

7. Album list shows sync and auto icons. One button filters All / Auto / Sync.
8. Creating an album with **+** offers, after add assets, settings, sync, and auto.
9. A person-filter album is a normal album with a person filter rule. After creating it, the user can share it with existing album sharing. Face matches can be wrong, and a shared photo is shared in full, including other people in it.
10. Filter rules use the shared filter system in item 5.

**How to implement**

1. Keep using existing album APIs: `POST /api/albums`, `PUT /api/albums/{id}`, `PUT /api/albums/{id}/assets`, and `DELETE /api/albums/{id}/assets`. Do not add a PixelUnion server table or album field.
2. Read and write the hidden description block with the existing album description field. Hide that block in the family app. Edit it only through album options.
3. Local-folder sync: select one or more local folders on the album. Upload missing photos if needed, then add them to that album. Reuse `SyncLinkedAlbumService` and `linkedRemoteAlbumId` where that still fits. Let a local folder target an album whose name differs from the folder name.
4. Filter rules: save the shared `SearchFilter` in the hidden description block. Re-run that Search with `POST /api/search/metadata` and structured `filter`, and `POST /api/search/smart` when the saved query is context/CLIP search. Page through metadata results. Smart/context search has no cursor in this Immich version and returns a ranked page.
5. Keep membership in sync with a local watcher/job on the phone. Official web, PC, and PixelUnion apps still see a normal album. Membership updates when this family client syncs.
6. Adding photos by hand is always allowed. If the user removes a photo that still matches a filter rule, keep that removal so the next sync does not put it back, unless the user adds the photo again.
7. On the Albums tab, show sync and auto icons, and one All / Auto / Sync button. Keep who has access on each album. Access filters stay in item 5.
8. After **+** and add assets, offer settings, sync, and auto.
9. Do not depend on PixelUnion enabling external libraries. Do not use Salvoxia folder-album-creator or `/api/libraries`. Computer import can still use Immich CLI or the web UI, then the normal album API.

**Effort:** Medium to hard. No PixelUnion server change for a client-driven album description block plus existing search, album add/remove, and album-share APIs.

**Follow-up after device test**

1. Start folder-to-album upload without locking the whole app.
2. Show progress in a way that still lets the user browse photos, albums, and settings.
3. Keep cancel available, and still open the album when the job finishes if the user is waiting for it.

Latest follow-up: album options for sync and auto, hidden description storage, All / Auto / Sync, and **+** offering settings, sync, and auto after add assets are in the app. Folder import now keeps syncing to the chosen album. Device retest is still needed.

---

## 13. Sort by

**Original request:** a way to sort by in a list. Confirmed list: **On this device**. Latest request: add Sort by on Library > People and Library > Places.

**Status:** Implementation is in the app. On this device sort is unchanged. Library > People can sort by next birthday with the birthday date, newest photo, or item count with the count. Library > Places can sort by closest with km from the current location, newest photo, or item count with the count. Closest asks for location consent, one time or all time. If the user refuses, they cannot sort by closest. Device retest is still needed. **Local.**

**Latest device test (2027-01-01):** Add Sort by in Library > People and Library > Places.

People:

- next birthday, showing the dates of birthdays: show first the person whose birthday is next, then in chronological order
- newest photo
- item count, showing the count

Places:

- closest, showing number of kms from current location. The app must ask the user for location consent, either one time or all time. If the user refuses, they cannot sort by closest.
- newest photo
- item count, showing the count

**Current state**

- Library card and full list: [`mobile/lib/presentation/pages/library.page.dart`](mobile/lib/presentation/pages/library.page.dart), [`mobile/lib/presentation/pages/local_album.page.dart`](mobile/lib/presentation/pages/local_album.page.dart).
- Title comes from `on_this_device` in [`mobile/lib/widgets/common/local_album_sliver_app_bar.dart`](mobile/lib/widgets/common/local_album_sliver_app_bar.dart).
- The full list has [`LocalAlbumSortButton`](mobile/lib/presentation/widgets/album/local_album_sort_button.widget.dart) for folder name, item count, and newest photo. Tapping the current mode again reverses the order.
- Sort mode and reverse are stored in local album settings and applied by [`localAlbumProvider`](mobile/lib/providers/infrastructure/album.provider.dart).
- The repository already supports `name`, `assetCount`, and `newestAsset` ([`mobile/lib/infrastructure/repositories/local_album.repository.dart`](mobile/lib/infrastructure/repositories/local_album.repository.dart)).
- [`localAlbumPreviewProvider`](mobile/lib/providers/infrastructure/album.provider.dart) keeps the Library card on newest photos.
- Library > People has [`PeopleSortButton`](mobile/lib/presentation/widgets/people/people_sort_button.widget.dart) for next birthday, newest photo, and item count. Next birthday shows the birthday date. Item count shows the count. People without a birthday stay last.
- Library > Places has [`PlaceSortButton`](mobile/lib/presentation/widgets/places/place_sort_button.widget.dart) for closest, newest photo, and item count. Closest shows km from the current location. Item count shows the count.
- Closest asks for location consent, one time or all time ([`PlacesLocationConsentDialog`](mobile/lib/presentation/widgets/places/places_location_consent_dialog.dart)). If the user refuses, closest is not applied.

**How to implement**

1. Keep Sort by on the On this device list: folder name, item count, and newest photo. Allow reverse order. Persist the choice locally.
2. Keep the library preview card usable; it can follow the same sort or stay on newest photos.
3. Add Sort by on Library > People: next birthday with the birthday date, newest photo, and item count with the count.
4. Add Sort by on Library > Places: closest with km from current location, newest photo, and item count with the count. Ask for location consent, either one time or all time, before closest can be used. If the user refuses, they cannot sort by closest.

**Effort:** Small. No server change.

---

## 14. Switch between PixelUnion servers

**Original request:** a quick way to switch the server between multiple servers. Above **Sign out**, show **Switch to {server name}**. Show as many buttons as servers the user has access to.

**Status:** Implementation is in the app. Switch to server is unchanged. Settings > Accessible servers can add and remove PixelUnion servers by hand, so the first switch does not require signing out and signing in again. A server added there has no saved session, so Switch to that server opens login for that host while the current session stays parked. Device retest is still needed. **Local.**

**Latest device test (2027-01-01):** Add a setting where the user can control which servers are accessible. The user must be able to add and remove servers by hand. This removes the need to first sign out, then reconnect with the other server, for the first time.

**Current state**

- Profile menu is [`mobile/lib/widgets/common/app_bar_dialog/app_bar_dialog.dart`](mobile/lib/widgets/common/app_bar_dialog/app_bar_dialog.dart). Switch rows sit above Sign out ([`mobile/lib/widgets/common/app_bar_dialog/app_bar_switch_servers.dart`](mobile/lib/widgets/common/app_bar_dialog/app_bar_switch_servers.dart)).
- Saved servers, display names, and parked sessions live in [`mobile/lib/services/pu_saved_servers.service.dart`](mobile/lib/services/pu_saved_servers.service.dart). Switching is [`mobile/lib/services/pu_server_switch.service.dart`](mobile/lib/services/pu_server_switch.service.dart).
- PixelUnion login still picks one `*.pixelunion.eu` environment through the portal ([`mobile/lib/services/pu_login.service.dart`](mobile/lib/services/pu_login.service.dart)). After that login, the host is added to the local list.
- Settings > **Accessible servers** ([`AccessibleServersSettings`](mobile/lib/widgets/settings/accessible_servers_settings.dart)) lists saved servers and can add or remove them by hand. The current server cannot be removed.
- A server added by hand appears in **Switch to {server name}**. The first switch opens login for that host without signing out of the current server.
- The profile drawer still shows the server URL ([`mobile/lib/widgets/common/app_bar_dialog/app_bar_server_info.dart`](mobile/lib/widgets/common/app_bar_dialog/app_bar_server_info.dart)).
- Networking “endpoint switching” only swaps LAN/external URLs for the **same** server.

**How to implement**

1. Keep a local list of PixelUnion servers this user has signed into on the phone: host, display name, and saved session.
2. Use the PixelUnion subdomain / host as `{server name}` unless a friendlier name is already stored.
3. In the profile menu, immediately above Sign out, add one **Switch to {server name}** button for every other saved server.
4. Switching restores that server’s saved session when the token is still valid. If it is not, open login for that host.
5. Sign out still signs out of the current server only.
6. Add a setting to add and remove accessible servers by hand. The first switch to a server added there must not require signing out and signing in again.
7. This repo has no PixelUnion portal API that lists every environment the account can access. Discovering the full portal list stays out of scope unless PixelUnion later exposes that list.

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

**Status:** Merged into item 11. After picking a local folder, the user can choose an existing album or create one with another name. Folder import now keeps that mapping as album sync. Device retest is still needed.

**Device test:** Device retest of the source/target mapping is still useful.

**Latest device test (2027-01-01):** See item 11.

---

## 17. Subalbums

**Original request:** having the ability to have subalbums. Low priority.

**Status:** Naming workaround is in the app, including subalbums nested to any depth, automatic creation of a missing parent album, and the album-list subalbum count. Access inheritance stays **WIP** and must not cascade. **Workaround.** Immich albums stay a flat list. Nested albums are ordinary albums whose server names use `{parent} > {album}`. True nested albums still need a PixelUnion/Immich server change.

**Latest device test (2027-01-01):** Support the case where there is no album named after the parent on the server. In this case, the app creates that parent album automatically. Access inheritance stays independent. Also: "Also add support for infinitely nested subalbums". The family app supports subalbums nested to any depth. Also: "For albums with subalbums, show in the list of albums after \"0 items\" and before \"owned\", \"2 subalbums\"". On the album list, an album that has subalbums shows the subalbum count after the item count and before the ownership label. Example: "0 items", then "2 subalbums", then "owned".

**Current state**

- There is no parent/child album field in Immich. Albums are independent.
- Official web, PC, and PixelUnion apps still show one full album name per album.
- The family Android app groups children under the parent: tap `{parent}`, then tap `{album}`. Nested children are hidden on the Albums tab when their parent is visible. Search and add-to-album pickers still list every album with the full server name.
- Opening a parent shows its own photos and its direct child albums. A nested album title shows the leaf name. **Create subalbum** stores `{parent} > {leaf}` and does not copy parent sharing or roles.
- The family app supports subalbums nested to any depth. Example: `Vacances > Plage > Matin`. Opening `Vacances` shows `Plage`; opening `Plage` shows `Matin`.
- If a child is named `{parent} > {album}` and no album exists whose name is `{parent}`, the app creates that parent album automatically. Missing intermediate ancestors are created too. The new parent is a normal album owned by the current user. Sharing and roles are not copied from the child.
- On the album list, an album that has subalbums shows the subalbum count after the item count and before the ownership label. Example: "0 items", then "2 subalbums", then "owned". The count is the number of direct child albums.
- Renaming a nested album edits the leaf only. Renaming a parent rewrites descendant prefixes for albums the current user can update. Deleting a parent does not delete children; the next album refresh recreates a missing parent when a nested child still uses that name.
- Access inheritance stays independent. Sharing a parent does **not** share children.

**How it looks**

- On the server, and in official apps: the child album name is `{parent} > {album}`. Example: parent `Vacances`, child `Vacances > Plage`.
- On the family Android app: tap `{parent}`, then tap `{album}`. The app hides the `{parent} > ` prefix and shows the nested albums inside the parent.
- The family app supports subalbums nested to any depth. Example: `Vacances > Plage > Matin`.
- If no album exists whose name is the parent, the app creates that parent album automatically.
- On the album list, an album that has subalbums shows the subalbum count after the item count and before the ownership label. Example: "0 items", then "2 subalbums", then "owned".
- Changing a parent album’s settings, such as who has access, does **not** change the children. Access inheritance is still **WIP** and needs more thought before any cascade is built.

**How it was implemented**

1. Keep each subalbum as a normal Immich album whose server name uses `{parent} > {album}`.
2. In the family Android app, group albums whose names start with `{parent} > ` under that parent.
3. Opening a parent shows its direct photos and its child albums. Tapping a child opens that album.
4. Official apps keep showing the full server names, so the hierarchy stays readable outside this app.
5. Do not copy parent sharing, roles, or other settings onto children.
6. If no album exists whose name is the parent, create that parent album automatically with existing album APIs. Create missing intermediate ancestors as well.
7. Support subalbums nested to any depth in the family app, using the same `{parent} > {album}` naming workaround.
8. On the album list, an album that has subalbums shows the subalbum count after the item count and before the ownership label. Example: "0 items", then "2 subalbums", then "owned".

**Effort:** Medium. True nested albums remain **Server** and blocked.

---

## 18. Link recognized people

**Original request:** Link a recognized person to its name on the server, its contact on the phone, and its Geneanet id, so the app can auto-fill birthdays, show a family tree, and similar features. Not necessary, but cool to consider. An earlier follow-up asked to automatically share that person’s photos with them. That photo share now belongs to item 11: a person-filter album, then share the album.

**Status:** Later. Not necessary. **Local / Existing API.** Do not implement now.

**Latest device test (2027-01-01):** The heading listed 18 with 11, 16, and 19. The body never asks to link a person to a contact, Geneanet id, or PixelUnion user. Keep this item as later linking. A person-filter album is part of item 11. Contact, Geneanet, and PixelUnion-user linking stay later.

**Current state**

- A recognized person already has a name and optional birthday on the PixelUnion/Immich server. People views already list the photos in which that person appears.
- The Android app does not link that person to a phone contact, a Geneanet profile, or a PixelUnion/Immich user account. Immich people have no stored mapping to a server user.
- Genealogy / Geneanet tree view is already listed as a later idea.
- Item 11 person-filter albums plus existing album sharing cover sharing that person’s photos.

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

**Status:** Merged into item 11. Any album can have filter rules, an auto album is a normal album, and adding photos by hand is always allowed. Device retest is still needed.

**Device test:** This item was a Missing proposal. The client flow is now in the app. Device retest is still needed.

**Latest device test (2027-01-01):** See item 11. Filter tweaks are item 5.

---

## 20. Settings What's new: PixelUnion and PU Family tabs

**Original request:** In Settings, "what's new", have 2 tabs, one for PixelUnion, one for PU Family. The second tab must include all the features that are added on top of PixelUnion by this project. Explained well. Organized well.

**Status:** Implementation is in the app. Settings > What's new has a **PixelUnion** tab and a **PU Family** tab. The PixelUnion tab keeps the existing PixelUnion release notes. The PU Family tab lists the family features added on top of PixelUnion, grouped and explained in English and French. **Local.**

**Current state**

- Settings opens [`WhatsNewPage`](mobile/lib/presentation/pages/feature_message/whats_new.page.dart).
- The PixelUnion tab still shows the existing highlight cards from [`feature_message.model.dart`](mobile/lib/domain/models/feature_message.model.dart).
- The PU Family tab lists family additions from this roadmap, grouped as albums and sharing, search and selection, people, dates and metadata, library and photo grid, and PixelUnion servers. That list includes album access, favorites-only sharing, subalbums, automatic albums, combined Search filters, Select all, featured photos, face merge, **Fix photo dates**, metadata edits, folder-to-album import, On this device sort, Group by Year, and switching PixelUnion servers.
- Later ideas that are not in the app, such as DigiKam rewrite, genealogy, calendar, and linking recognized people, stay off this screen.

**How to implement**

1. Keep the existing What's new route from Settings.
2. Add two tabs: **PixelUnion** and **PU Family**.
3. Leave the PixelUnion highlight cards on the first tab.
4. On the PU Family tab, list every family feature currently in the app, with a short explanation of where to find it and what it does.
5. Keep English and French strings for this screen.

**Effort:** Small. No server change.

---

## Blocked on PixelUnion (need a server change)

These stay documented and unimplemented unless the family later self-hosts a server this fork can change.

| Item                           | Why it is blocked                                                                     | Local substitute                                                                                    |
| ------------------------------ | ------------------------------------------------------------------------------------- | --------------------------------------------------------------------------------------------------- |
| Viewer light                   | No fourth album role                                                                  | Not needed. Share the companion favorites album instead                                             |
| Full DigiKam write/search      | Immich stores/searches only a subset; hosted users cannot run sidecar filesystem jobs | Not a priority. Save only fields `PUT /assets` and tags already support                             |
| External-library folder import | `/api/libraries` is blocked                                                           | In-app album sync or import from selected local folders, after upload through the normal album API  |
| Nested albums                  | Immich albums have no parent/child field                                              | Done: name children `{parent} > {album}` on the server; family app shows tap parent, then tap album, nested to any depth; missing parents are created automatically; album list shows the subalbum count |

Displaying and setting the existing **owner / editor / viewer** roles is **not** blocked. Favorites-only sharing, filename-date repair, and album folder sync are **local**.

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

**Status:** Later. See item 18 for linking a recognized person to a Geneanet id. Sharing that person’s photos is item 11: a person-filter album, then share the album.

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

**Status:** Naming workaround is in the app. See item 17. Nested subalbums, missing-parent auto-create, and the album-list subalbum count are in the app. Access inheritance stays WIP and must not cascade.

Keep the `{parent} > {album}` server names and the family-app tap-through. Do not auto-apply parent access changes to children.

---

## Suggested build order after this document

1. Album access on photo details and album list; show owner/editor/viewer.
2. Select all in a view.
3. Face profile photo through **Set as**, after dropping **Select featured photo**; merge on Android.
4. One shared filter system on Search, album views, people views, places views, favorites view, and the album list, including the Star rating, Favorites, In an album, In archive, **Shared with**, and **I am** tweaks.
5. Companion albums and favorites-only sharing. Changing the naming convention asks whether to rename current albums, then adds the new marker and removes the old one.
6. Filename-date repair on the same photo grid as the rest of the app, with pattern buttons for YY, YYYY, DD, MM, HH, and the second MM. Keep the date-repair rules in item 9b.
7. Expand the metadata editor for fields existing APIs can save.
8. Albums as the organization unit: local-folder import or sync, filter rules, adding photos by hand, hidden description options, All / Auto / Sync, and **+** offering settings, sync, and auto after add assets.
9. DigiKam file rewrite, genealogy, and calendar stay later.
10. Sort by on On this device, Library > People, and Library > Places.
11. Switch between PixelUnion servers, and add or remove accessible servers by hand.
12. Group by Year.
13. Subalbums via `{parent} > {album}` names, nested to any depth. If no album exists whose name is the parent, the app creates that parent album automatically. On the album list, an album with subalbums shows the subalbum count after the item count and before the ownership label. Access inheritance stays independent.
14. Device-test follow-ups already in the app still need retest: Photos-tab access overlay, earlier featured-photo save path, album filters All / Shared with / I am, Search **Shared with** / **I am**, background folder-to-album upload, **Import as album** on On this device, Folders Select all, auto-merge when a chosen person name already exists, On this device sort, item 8 roles and companion albums, and the earlier auto-album client flow.
15. Latest device test (2027-01-01) requested changes are not done: drop **Select featured photo** and use **Set as**; shared filters; naming-convention rename prompt; date-repair grid and pattern buttons; album sync and auto options in a hidden description block; People and Places sort; add/remove accessible servers. Item 17 nested subalbums, missing-parent auto-create, and the album-list subalbum count are in the app.
16. Item 18, linking recognized people, stays later and is not necessary. A person-filter album belongs to item 11. Item 12 stays later.
17. Item 20: Settings What's new has a PixelUnion tab and a PU Family tab. The PU Family tab lists the family features added on top of PixelUnion.

## Out of scope until explicitly requested

- Changing PixelUnion or Immich server code
- DigiKam cross-compatibility and delete-and-reupload of rewritten originals
- Geneanet / tree view, and linking recognized people to a server name, phone contact, Geneanet id, or PixelUnion user
- Calendar linking
- Publishing to the Play Store
- Implementing the features in this documentation step
