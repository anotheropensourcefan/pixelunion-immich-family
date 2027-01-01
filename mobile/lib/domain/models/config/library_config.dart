import 'package:flutter/foundation.dart';
import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:immich_mobile/domain/models/people_sort.dart';
import 'package:immich_mobile/domain/models/place_sort.dart';

part 'library_config.freezed.dart';

@freezed
abstract class LibraryConfig with _$LibraryConfig {
  const factory LibraryConfig({
    @Default(PeopleSortMode.itemCount) PeopleSortMode peopleSortMode,
    @Default(false) bool peopleIsReverse,
    @Default(PlaceSortMode.newestPhoto) PlaceSortMode placeSortMode,
    @Default(false) bool placeIsReverse,
    @Default(false) bool placesLocationAllTime,
  }) = _LibraryConfig;
}
