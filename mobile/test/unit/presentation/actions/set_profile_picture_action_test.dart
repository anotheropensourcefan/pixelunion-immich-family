import 'package:flutter_test/flutter_test.dart';
import 'package:immich_mobile/domain/models/person.model.dart';
import 'package:immich_mobile/presentation/actions/set_profile_picture.action.dart';
import 'package:immich_mobile/utils/person_avatar.dart';

void main() {
  test('keeps only named people from the photo', () {
    const named = Person(id: '1', name: 'Alice');
    const unnamed = Person(id: '2', name: '');
    const blank = Person(id: '3', name: '   ');

    expect(identifiedPeopleInPhoto([named, unnamed, blank]), [named]);
  });

  test('returns empty when the photo has no identified people', () {
    expect(identifiedPeopleInPhoto(const [Person(id: '1', name: '')]), isEmpty);
  });

  test('uses the remote asset id when setting a featured photo', () {
    expect(featuredPhotoAssetId(remoteId: 'remote-asset'), 'remote-asset');
  });
}
