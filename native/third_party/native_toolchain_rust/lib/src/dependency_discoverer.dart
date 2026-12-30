import 'dart:io';

import 'package:logging/logging.dart';
import 'package:meta/meta.dart';
import 'package:path/path.dart' as path;

/// Converts a file system path to a URI, handling Windows extended paths.
///
/// See: https://github.com/dart-lang/core/issues/980
Uri _pathToUri(String rawPath) {
  if (!Platform.isWindows) {
    return path.toUri(rawPath);
  }

  var cleanPath = rawPath.replaceAll('/', r'\');
  if (cleanPath.length >= 8 &&
      cleanPath.substring(0, 8).toUpperCase() == r'\\?\UNC\') {
    cleanPath = r'\\' + cleanPath.substring(8);
  } else if (cleanPath.startsWith(r'\\?\')) {
    cleanPath = cleanPath.substring(4);
  }
  return path.toUri(cleanPath);
}

@internal
interface class DependencyDiscoverer {
  const DependencyDiscoverer(this.logger);

  final Logger logger;

  /// Finds all the source dependencies listed in the specified Cargo dep-info
  /// file.
  ///
  /// The dep-info file itself is intentionally **not** included in the result:
  /// Cargo refreshes its mtime on every invocation (even no-op rebuilds), which
  /// causes Flutter's build graph to detect mid-build modifications and emit
  /// `File modified during build. Build must be rerun.` warnings. The source
  /// files parsed out of the dep-info already provide complete change-detection
  /// coverage for incremental rebuilds.
  ///
  /// Cargo Makefile dep-info escapes spaces as `\ `. A naive split on spaces
  /// breaks Windows project paths such as `GitHub AOSF`.
  Iterable<Uri> discover(String dependencyFilePath) {
    logger.fine('Discovering dependencies in $dependencyFilePath');
    final rawContent = File(dependencyFilePath).readAsStringSync();
    final normalized = rawContent.replaceAll(RegExp(r'\\\r?\n'), ' ');
    final dependencies = <Uri>[];

    for (final line in normalized.split(RegExp(r'\r?\n'))) {
      final trimmed = line.trim();
      if (trimmed.isEmpty) {
        continue;
      }

      final colonIndex = trimmed.indexOf(': ');
      final depsString = colonIndex != -1
          ? trimmed.substring(colonIndex + 2)
          : trimmed;
      for (final token in depsString.split(RegExp(r'(?<!\\) +'))) {
        if (token.isEmpty) {
          continue;
        }
        dependencies.add(_pathToUri(token.replaceAll(r'\ ', ' ')));
      }
    }

    return dependencies;
  }
}
