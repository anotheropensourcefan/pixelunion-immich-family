import 'package:flutter/foundation.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'filename_date_config.freezed.dart';

@freezed
abstract class FilenameDateConfig with _$FilenameDateConfig {
  const factory FilenameDateConfig({@Default('') String descriptionPattern}) = _FilenameDateConfig;
}
