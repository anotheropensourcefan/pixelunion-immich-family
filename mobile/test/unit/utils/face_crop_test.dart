import 'package:flutter_test/flutter_test.dart';
import 'package:immich_mobile/domain/models/person.model.dart';
import 'package:immich_mobile/utils/face_crop.dart';

void main() {
  test('defaults to a centered crop when the face box is missing', () {
    expect(faceCropRect(null), kDefaultCropRect);
  });

  test('defaults the crop to the person face with padding', () {
    const face = FaceBox(imageWidth: 100, imageHeight: 100, x1: 40, y1: 40, x2: 60, y2: 60);

    final crop = faceCropRect(face);

    expect(crop.left, lessThan(0.40));
    expect(crop.top, lessThan(0.40));
    expect(crop.right, greaterThan(0.60));
    expect(crop.bottom, greaterThan(0.60));
    expect(crop.left, greaterThanOrEqualTo(0));
    expect(crop.top, greaterThanOrEqualTo(0));
    expect(crop.right, lessThanOrEqualTo(1));
    expect(crop.bottom, lessThanOrEqualTo(1));
    expect(crop.center.dx, closeTo(0.5, 0.01));
    expect(crop.center.dy, closeTo(0.5, 0.01));
  });
}
