import 'dart:math' as math;
import 'dart:ui';

import 'package:immich_mobile/domain/models/person.model.dart';

const kDefaultCropRect = Rect.fromLTRB(0.1, 0.1, 0.9, 0.9);

/// Normalized square crop that defaults to [face], with padding around the box.
///
/// Falls back to [kDefaultCropRect] when the face box cannot be used.
Rect faceCropRect(FaceBox? face, {double paddingFraction = 0.45}) {
  if (face == null || face.imageWidth <= 0 || face.imageHeight <= 0) {
    return kDefaultCropRect;
  }

  final imageWidth = face.imageWidth.toDouble();
  final imageHeight = face.imageHeight.toDouble();
  final left = face.x1.clamp(0, face.imageWidth).toDouble();
  final top = face.y1.clamp(0, face.imageHeight).toDouble();
  final right = face.x2.clamp(0, face.imageWidth).toDouble();
  final bottom = face.y2.clamp(0, face.imageHeight).toDouble();
  if (right <= left || bottom <= top) {
    return kDefaultCropRect;
  }

  final faceWidth = right - left;
  final faceHeight = bottom - top;
  final pad = paddingFraction * math.max(faceWidth, faceHeight);

  var cropLeft = left - pad;
  var cropTop = top - pad;
  var cropRight = right + pad;
  var cropBottom = bottom + pad;

  final side = math.max(cropRight - cropLeft, cropBottom - cropTop);
  final centerX = (cropLeft + cropRight) / 2;
  final centerY = (cropTop + cropBottom) / 2;
  cropLeft = centerX - side / 2;
  cropRight = centerX + side / 2;
  cropTop = centerY - side / 2;
  cropBottom = centerY + side / 2;

  if (cropLeft < 0) {
    cropRight -= cropLeft;
    cropLeft = 0;
  }
  if (cropTop < 0) {
    cropBottom -= cropTop;
    cropTop = 0;
  }
  if (cropRight > imageWidth) {
    cropLeft -= cropRight - imageWidth;
    cropRight = imageWidth;
  }
  if (cropBottom > imageHeight) {
    cropTop -= cropBottom - imageHeight;
    cropBottom = imageHeight;
  }

  cropLeft = cropLeft.clamp(0, imageWidth);
  cropTop = cropTop.clamp(0, imageHeight);
  cropRight = cropRight.clamp(0, imageWidth);
  cropBottom = cropBottom.clamp(0, imageHeight);

  if (cropRight <= cropLeft || cropBottom <= cropTop) {
    return kDefaultCropRect;
  }

  return Rect.fromLTRB(cropLeft / imageWidth, cropTop / imageHeight, cropRight / imageWidth, cropBottom / imageHeight);
}
