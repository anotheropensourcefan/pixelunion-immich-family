import 'package:flutter_test/flutter_test.dart';
import 'package:immich_mobile/domain/models/person.model.dart';
import 'package:immich_mobile/presentation/widgets/images/remote_image_provider.dart';
import 'package:immich_mobile/utils/person_avatar.dart';

import '../presentation/presentation_context.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await PresentationContext.create();
  });

  test('featuredPhotoAssetId keeps a remote asset id', () {
    expect(featuredPhotoAssetId(remoteId: 'asset-1'), 'asset-1');
  });

  test('featuredPhotoAssetId ignores a missing remote id', () {
    expect(featuredPhotoAssetId(remoteId: null), isNull);
    expect(featuredPhotoAssetId(remoteId: ''), isNull);
  });

  test('personAvatarImage uses the selected asset until the cropped thumbnail is ready', () {
    const person = Person(id: 'person-1', name: 'Ada');

    final preview = personAvatarImage(person, featuredAssetId: 'asset-1') as RemoteImageProvider;
    final face = personAvatarImage(person) as RemoteImageProvider;

    expect(preview.url, contains('/assets/asset-1/thumbnail'));
    expect(face.url, contains('/people/person-1/thumbnail'));
  });
}
