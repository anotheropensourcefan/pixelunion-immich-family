# Family Android roadmap

This fork is a family Android client on top of PixelUnion’s Immich fork. The app talks to **PixelUnion hosted** servers. Implementation stays **local / client-side**, or uses **existing Immich APIs**. PixelUnion cannot be patched from this repo.

Updates flow:

```text
Immich  →  PixelUnion (`pixelunion` remote)  →  this fork (`origin`)
```

Keep family changes small so PixelUnion merges stay manageable. Prefer new files and small hooks over rewriting Immich screens.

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
6. Person exclude / only-this-person / photos with no person.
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
17. Later / low priority: subalbums.

---

## 1. See which albums a photo is in, and who has access to each album

**Original request:** Pouvoir voir dans quels albums chaque photo est + voir qui a accès à chaque album

**Status:** Done on mobile for remote photos. Photo details list containing albums and who has access, with roles. Local-only photos still hide **Appears in**. **Local.**

**Current state**

- Remote photos already list containing albums under **Appears in** in [`mobile/lib/presentation/widgets/asset_viewer/asset_details/appears_in_details.widget.dart`](mobile/lib/presentation/widgets/asset_viewer/asset_details/appears_in_details.widget.dart).
- Data comes from the local Drift join `albumsContainingAssetProvider` / `getAlbumsContainingAsset`. The server equivalent is `GET /api/albums?assetId=`.
- Local-only (not yet uploaded) photos do not show this section.
- Album tiles in that list show owned vs shared-by-owner ([`mobile/lib/presentation/widgets/album/album_tile.dart`](mobile/lib/presentation/widgets/album/album_tile.dart)). They do **not** list who has access.

**How to implement**

1. Keep the existing Appears-in list.
2. For each album, load members from local `remoteAlbumUser` rows ([`mobile/lib/data/db/main/table/remote/album_user.dart`](mobile/lib/data/db/main/table/remote/album_user.dart)).
3. Show avatars or names plus role (`owner` / `editor` / `viewer`) on the photo details sheet.
4. Tapping an album still opens the album; tapping access can open album options.

**Effort:** Small. No server change.

---

## 2. Profile photos

**Original request:** Photos de profil -> sur l'ordi

**Status:** Done on Android. Person faces and user avatars already show. **Local / Existing API.**

**Current state**

- Immich/PixelUnion web already shows user profile images and person thumbnails.
- Mobile shows person faces in people views. User avatars already exist (`UserCircleAvatar`).

**How to implement on Android**

- Reuse existing person thumbnail and user avatar widgets.
- No new server work. Treat this as UI polish if a family screen still hides profile photos.

**Effort:** Small, only if a screen is missing them.

---

## 3. Change the profile photo of a recognized face

**Original request:** Changer les photos de profil des visages reconnus

**Status:** Done on mobile. Person options can pick a featured photo and save `featureFaceAssetId`. **Existing API.**

**Current state**

- Web sets a person’s feature photo with `featureFaceAssetId`.
- Mobile person options only edit name and birthday ([`mobile/lib/presentation/widgets/people/person_option_sheet.widget.dart`](mobile/lib/presentation/widgets/people/person_option_sheet.widget.dart)).
- [`mobile/lib/data/server/person.dart`](mobile/lib/data/server/person.dart) `update()` sends only `name` and `birthDate`.
- OpenAPI `PersonUpdateDto` already includes `featureFaceAssetId`.

**How to implement**

1. On a person page, add “Use as profile photo” for a selected face/asset.
2. Call `PUT /api/people/{id}` with `featureFaceAssetId`.
3. Refresh the local person row so the new thumbnail shows immediately.

**Effort:** Small to medium. No server change.

---

## 4. Merge several recognized faces

**Original request:** Fusionner plusieurs visages reconnus

**Status:** Done on mobile. Person page can merge selected faces with `POST /api/people/merge`. Merge is capped at 5 people. **Existing API.**

**Current state**

- Web merge UI: `MergeFaceSelector.svelte`, `PersonMergeSuggestionModal.svelte`.
- API: `POST /api/people/merge`.
- Mobile has no merge action.

**How to implement**

1. On the people list or a person page, add Merge.
2. Let the user pick one or more other people to merge into the current person.
3. Call `POST /api/people/merge` with `{ ids: [target, ...others] }`.
4. Refresh local people/faces after success.

**Effort:** Medium. No server change.

---

## 5. Album list: see who has access, and filter that list by access

**Original request:** Dans la liste des albums, voir qui y a accès, et pouvoir filtrer par accès cette même liste

**Status:** Done. Album list tiles and cards show who has access and roles. Filters include editor, viewer, and shared with a person. The owner filter is **My albums**. **Local.**

**Current state**

- Album page shows shared-user avatars ([`mobile/lib/widgets/album/remote_album_shared_user_icons.dart`](mobile/lib/widgets/album/remote_album_shared_user_icons.dart)).
- Album options lists names and emails ([`mobile/lib/presentation/pages/album_options.page.dart`](mobile/lib/presentation/pages/album_options.page.dart)), without roles.
- List tiles show only owned / shared-by-owner.
- List filters today: All / Shared with me / My albums ([`mobile/lib/models/albums/album_search.model.dart`](mobile/lib/models/albums/album_search.model.dart)).

**How to implement**

1. On each album list tile or card, show member avatars from local `remoteAlbumUser`.
2. Extend album list filters, for example:
   - shared with person X
   - I am owner
   - I am editor
   - I am viewer
3. Apply those filters in the local album query ([`mobile/lib/domain/services/remote_album.service.dart`](mobile/lib/domain/services/remote_album.service.dart) and [`mobile/lib/presentation/widgets/album/album_selector.widget.dart`](mobile/lib/presentation/widgets/album/album_selector.widget.dart)).

**Effort:** Medium. No server change. Roles are already synced.

---

## 6. Combined filters: album + another album + favorites + a person

**Original request:** Combiner des filtres : 1 album + 1 autre album + les favs + 1 personne

**Status:** Done. Search can combine albums, favorites, and people. It still sends the older flat search fields. **Existing API.**

**Current state**

- Mobile Search combines people, favorites, tags, dates, location, camera, media type ([`mobile/lib/models/search/search_filter.model.dart`](mobile/lib/models/search/search_filter.model.dart)).
- [`mobile/lib/infrastructure/repositories/search_api.repository.dart`](mobile/lib/infrastructure/repositories/search_api.repository.dart) sends deprecated flat fields. It does **not** send `albumIds`.
- The Immich API already accepts `albumIds` as AND (asset must be in every listed album) and `isFavorite`.
- Structured v3.2+ search also supports `filter.albumIds.all`.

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

**Status:** Missing. Mobile can only **include** selected people. **Existing API.**

**Current state**

- People picker only adds include-IDs ([`mobile/lib/widgets/search/search_filter/people_picker.dart`](mobile/lib/widgets/search/search_filter/people_picker.dart)).
- Flat `personIds` means “all of these people appear”.
- Structured search supports `personIds.none` and `hasPeople.eq = false`.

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

**Status:** Split. 8a is partial. 8b is missing. Both parts are client/API work.

### 8a. Show and set owner / editor / viewer

**Status:** Partial. Roles are shown on album options, lists, and photo details. Adding a person still defaults to editor. There is no role picker and no change-role action. **Local / Existing API.**

- Server roles are already `owner`, `editor`, `viewer` ([`server/src/enum.ts`](server/src/enum.ts)).
- Web can change a member’s role (`updateAlbumUser`).
- Mobile stores roles, but add-user always uses editor, and the options list does not show or change editor vs viewer.

**How to implement:** show the three existing roles on album options and on share; let the owner pick editor or viewer when adding someone; call `PUT /api/albums/{id}/user/{userId}` to change role.

### 8b. Favorites-only share via companion album

**Status:** Missing. Share still uses the original album. There are no companion albums, naming setting, or share-all vs favorites-only choice. **Local / Existing API.** No server role change.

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

**Status:** Done for the fields existing Immich APIs can save: date, location, description, tags, and rating. Extra EXIF/XMP display is still optional and absent. Full DigiKam write/search remains **Server**, and is **not a priority**. **Local / Existing API.**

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

**Status:** Done. Library can scan filenames, show patterns, and write dates only after confirmation. The unmatched list shows the first 30 names. **Local / Existing API.**

**Current state**

- Dates are often missing from metadata but present in the filename. Example: `20261218 photo de mamie` means 18 December 2026.
- Immich can store a corrected `dateTimeOriginal` through `PUT /api/assets/{id}` without rewriting the original file on a hosted server ([`mobile/lib/domain/services/asset.service.dart`](mobile/lib/domain/services/asset.service.dart), [`mobile/lib/presentation/actions/edit_datetime.action.dart`](mobile/lib/presentation/actions/edit_datetime.action.dart)).
- The referenced desktop tool is [FlorianKrauseResearch/Immich-Metadata-Update](https://github.com/FlorianKrauseResearch/Immich-Metadata-Update). It is optional extra help, not the primary path.

**How to implement**

1. Scan asset filenames for local photos and for already imported remote assets.
2. Detect one or more regex/date patterns. The library may use different patterns for different photo sets.
3. Show detected patterns and example matches. **Do not change any date until the user confirms.**
4. Let the user accept, edit, or reject each pattern, and apply only the confirmed groups.
5. Write accepted dates with existing `PUT /api/assets/{id}` `dateTimeOriginal`.
6. Keep a review list of unmatched filenames so the user can add a custom regex.

**Effort:** Medium to hard. No server change.

---

## 10. Select all photos in a view

**Original request:** Pouvoir tout sélectionner dans une vue

**Status:** Mostly done. Select all / Deselect all works on timeline, album, favorites, person, and search, including remaining search pages. Library **Folders** still has no Select all. **Local.**

**Current state**

- Timeline day/month headers can select a bucket ([`mobile/lib/presentation/widgets/timeline/header.widget.dart`](mobile/lib/presentation/widgets/timeline/header.widget.dart), [`mobile/lib/providers/timeline/multiselect.provider.dart`](mobile/lib/providers/timeline/multiselect.provider.dart)).
- Search groups assets with no headers, so there is no bucket select-all.
- There is no “select everything in this album / search / timeline / favorites / person view”.
- Backup album picker select-all selects **albums**, not photos.

**How to implement**

1. Add Select all / Deselect all on the current photo view (timeline, album, search, favorites, person, folder).
2. Load the assets of the current `TimelineService` (or the current search result pages) and call the existing multiselect notifier.
3. For large libraries, select all loaded assets first; if the view is paginated, either page through or warn that only loaded photos are selected.
4. Keep readonly mode from offering select-all.

**Effort:** Small to medium. No server change.

---

## 11. Easier import

**Original request:** Importation plus facile — https://pixelunion.eu/fr/blog/immich-folder-album-creator

**Status:** Done. The app can create or reuse an album from a selected local folder, upload missing photos, and add them. Target picking is item 16. **Local / Existing API.** The linked desktop tool is the wrong primary tool for hosted PixelUnion.

**Current state**

- PixelUnion’s blog points at [Salvoxia/immich-folder-album-creator](https://github.com/Salvoxia/immich-folder-album-creator).
- That tool builds albums from an **external library** folder tree mounted on the Immich server.
- PixelUnion blocks `/api/libraries` ([`server/src/middleware/blocked-route.guard.ts`](server/src/middleware/blocked-route.guard.ts)).
- folder-album-creator **3.0.0** targets Immich **v4**. This fork is Immich **v3.4.3**.
- Android already knows device folders as local albums. [`mobile/lib/domain/services/sync_linked_album.service.dart`](mobile/lib/domain/services/sync_linked_album.service.dart) can create a remote album for a local album and later add uploaded assets. Today that path is gated behind backup setting `syncAlbums`.

**How to implement**

1. Add an in-app action: **Create album from selected local folder**.
2. Let the user pick a device folder / local album already known to the app.
3. Create or reuse a remote album, upload missing photos if needed, then add the uploaded assets.
4. Reuse local-album linking from `SyncLinkedAlbumService`, without requiring the global `syncAlbums` backup setting.
5. Computer import can still use Immich CLI or the web UI, then the normal album API. Do not use Salvoxia folder-album-creator or `/api/libraries`.

Do not depend on PixelUnion enabling external libraries.

**Effort:** Medium. No server change.

---

## 13. Sort by on On this device

**Original request:** a way to sort by in a list. Confirmed list: **On this device**.

**Status:** Missing on the local folder list. **Local.**

**Current state**

- Library card and full list: [`mobile/lib/presentation/pages/library.page.dart`](mobile/lib/presentation/pages/library.page.dart), [`mobile/lib/presentation/pages/local_album.page.dart`](mobile/lib/presentation/pages/local_album.page.dart).
- Title comes from `on_this_device` in [`mobile/lib/widgets/common/local_album_sliver_app_bar.dart`](mobile/lib/widgets/common/local_album_sliver_app_bar.dart).
- [`localAlbumProvider`](mobile/lib/providers/infrastructure/album.provider.dart) always sorts with `SortLocalAlbumsBy.newestAsset`.
- The repository already supports `name`, `assetCount`, and `newestAsset` ([`mobile/lib/infrastructure/repositories/local_album.repository.dart`](mobile/lib/infrastructure/repositories/local_album.repository.dart)).
- There is no Sort by control on this screen. The remote Albums tab already has one in [`mobile/lib/presentation/widgets/album/album_selector.widget.dart`](mobile/lib/presentation/widgets/album/album_selector.widget.dart).

**How to implement**

1. Add a Sort by control on the On this device list, using the remote album sort menu as the UI pattern.
2. Offer at least folder name, item count, and newest photo. Allow reverse order.
3. Persist the choice locally. Apply it to the full On this device list.
4. Keep the library preview card usable; it can follow the same sort or stay on newest photos.

**Effort:** Small. No server change.

---

## 14. Switch between PixelUnion servers

**Original request:** a quick way to switch the server between multiple servers. Above **Sign out**, show **Switch to {server name}**. Show as many buttons as servers the user has access to.

**Status:** Missing. The profile menu still goes from Billing to Sign out. The app keeps one session. **Local.**

**Current state**

- Profile menu is [`mobile/lib/widgets/common/app_bar_dialog/app_bar_dialog.dart`](mobile/lib/widgets/common/app_bar_dialog/app_bar_dialog.dart). Sign out is the last action, after App logs, Free up space, Settings, and Billing.
- The app keeps one session: one `serverUrl`, one `serverEndpoint`, one access token ([`mobile/lib/domain/models/store.model.dart`](mobile/lib/domain/models/store.model.dart)).
- PixelUnion login picks one `*.pixelunion.eu` environment through the portal ([`mobile/lib/services/pu_login.service.dart`](mobile/lib/services/pu_login.service.dart)). There is no in-app server list.
- The profile drawer shows the server URL, not a separate instance display name ([`mobile/lib/widgets/common/app_bar_dialog/app_bar_server_info.dart`](mobile/lib/widgets/common/app_bar_dialog/app_bar_server_info.dart)).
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

**Status:** Missing. Settings > Photo Grid > Group by still offers only Month + day and Month. **Local.**

**Current state**

- Settings UI: [`mobile/lib/widgets/settings/asset_list_settings/asset_list_group_settings.dart`](mobile/lib/widgets/settings/asset_list_settings/asset_list_group_settings.dart).
- Current choices: **Month + day** (`GroupAssetsBy.day`) and **Month** (`GroupAssetsBy.month`).
- Enum: [`mobile/lib/domain/models/timeline.model.dart`](mobile/lib/domain/models/timeline.model.dart) has `day`, `month`, `auto`, `none`. There is no `year`.
- Bucket SQL only handles day (`group_by = 0`) and month (`group_by = 1`) in [`mobile/lib/data/db/main/query/merged_asset.drift`](mobile/lib/data/db/main/query/merged_asset.drift) and [`mobile/lib/infrastructure/repositories/timeline.repository.dart`](mobile/lib/infrastructure/repositories/timeline.repository.dart).
- Headers only know month / day / month+day ([`mobile/lib/presentation/widgets/timeline/header.widget.dart`](mobile/lib/presentation/widgets/timeline/header.widget.dart)).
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

**Status:** Partial. The folder-to-album flow can type another name, but it cannot pick an existing album with a different name. **Local / Existing API.** Extends existing item 11 without changing that number.

**Current state**

- In-app flow: [`mobile/lib/presentation/pages/folder_album.page.dart`](mobile/lib/presentation/pages/folder_album.page.dart) and [`mobile/lib/domain/services/folder_album.service.dart`](mobile/lib/domain/services/folder_album.service.dart).
- The user picks a local folder, then types an album name. The default is the folder name.
- [`SyncLinkedAlbumService.ensureLinkedRemoteAlbum`](mobile/lib/domain/services/sync_linked_album.service.dart) reuses `linkedRemoteAlbumId` if present, otherwise looks up a remote album **by that typed name**, otherwise creates a new album with that name.
- There is no picker for an existing remote album. A folder named `Christmas` does not land in `Happy Christmas!` unless the user types that exact name, and only if no previous link exists.
- Backup album sync still matches unlinked folders by the local folder name ([`_handleUnlinkedAlbum`](mobile/lib/domain/services/sync_linked_album.service.dart)).
- The link field already exists: `LocalAlbum.linkedRemoteAlbumId`.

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

**Status:** Later / low priority. **Workaround.** Immich albums are a flat list. Nested albums would need a PixelUnion/Immich server change, which this fork cannot make.

**Current state**

- There is no parent/child album field in Immich. Albums are independent.
- Official web, PC, and PixelUnion apps show one album name per album.
- The family Android app already opens one album at a time from the album list.

**How it should look**

- On the server, and in official apps: the child album name is `{parent} > {album}`. Example: parent `Vacances`, child `Vacances > Plage`.
- On the family Android app: tap `{parent}`, then tap `{album}`. The app can hide the `{parent} > ` prefix and show the nested albums inside the parent.
- Changing a parent album’s settings, such as who has access, could later change the children too. That must **not** happen automatically. Access inheritance is **WIP** and needs more thought before any cascade is built.

**How to implement later**

1. Keep each subalbum as a normal Immich album whose server name uses `{parent} > {album}`.
2. In the family Android app, group albums whose names start with `{parent} > ` under that parent.
3. Opening a parent shows its direct photos and its child albums. Tapping a child opens that album.
4. Official apps keep showing the full server names, so the hierarchy stays readable outside this app.
5. Do not copy parent sharing, roles, or other settings onto children unless a later decision asks for an explicit, confirmed action.

**Effort:** Medium if done as a naming workaround. True nested albums are **Server** and blocked. Do not implement now.

---

## Blocked on PixelUnion (need a server change)

These stay documented and unimplemented unless the family later self-hosts a server this fork can change.

| Item                           | Why it is blocked                                                                     | Local substitute                                                                                     |
| ------------------------------ | ------------------------------------------------------------------------------------- | ---------------------------------------------------------------------------------------------------- |
| Viewer light                   | No fourth album role                                                                  | Not needed. Share the companion favorites album instead                                              |
| Full DigiKam write/search      | Immich stores/searches only a subset; hosted users cannot run sidecar filesystem jobs | Not a priority. Save only fields `PUT /assets` and tags already support                              |
| External-library folder import | `/api/libraries` is blocked                                                           | In-app create album from a selected local folder, after upload through the normal album API          |
| Nested albums                  | Immich albums have no parent/child field                                              | Later: name children `{parent} > {album}` on the server; family app shows tap parent, then tap album |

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

**Status:** Later.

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

**Status:** Later / low priority. See item 17.

Keep the `{parent} > {album}` server names and the family-app tap-through. Do not auto-apply parent access changes to children. That part is still WIP.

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
14. Subalbums stay later / low priority.

## Out of scope until explicitly requested

- Changing PixelUnion or Immich server code
- DigiKam cross-compatibility and delete-and-reupload of rewritten originals
- Geneanet / tree view
- Calendar linking
- Publishing to the Play Store
- Implementing the features in this documentation step
