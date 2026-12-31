import 'package:flutter/painting.dart';
import 'package:immich_mobile/domain/models/person.model.dart';
import 'package:immich_mobile/presentation/widgets/images/remote_image_provider.dart';
import 'package:immich_mobile/utils/image_url_builder.dart';

/// Remote asset id used when calling `PUT /people/{id}` with `featureFaceAssetId`.
String? featuredPhotoAssetId({String? remoteId}) {
  if (remoteId == null || remoteId.isEmpty) {
    return null;
  }
  return remoteId;
}

/// Avatar image for [person].
///
/// After a featured-photo save, [featuredAssetId] shows that asset immediately.
/// The cropped `/people/{id}/thumbnail` is generated asynchronously, so waiting
/// for it leaves the old face on screen and can surface image-load errors.
ImageProvider personAvatarImage(Person person, {String? featuredAssetId}) {
  if (featuredAssetId != null && featuredAssetId.isNotEmpty) {
    return RemoteImageProvider(url: getThumbnailUrlForRemoteId(featuredAssetId));
  }

  return RemoteImageProvider(url: getFaceThumbnailUrl(person.id, updatedAt: person.updatedAt));
}

void ignorePersonAvatarError(Object exception, StackTrace? stackTrace) {}
