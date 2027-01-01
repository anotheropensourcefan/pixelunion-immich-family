import 'package:flutter/foundation.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'person.model.freezed.dart';

@freezed
abstract class Person with _$Person {
  const factory Person({required String id, required String name, DateTime? updatedAt, DateTime? birthDate}) = _Person;
}

/// Face bounding box on an asset, in pixels of [imageWidth] x [imageHeight].
class FaceBox {
  const FaceBox({
    required this.imageWidth,
    required this.imageHeight,
    required this.x1,
    required this.y1,
    required this.x2,
    required this.y2,
  });

  final int imageWidth;
  final int imageHeight;
  final int x1;
  final int y1;
  final int x2;
  final int y2;
}
