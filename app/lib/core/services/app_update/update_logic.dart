// When to tell the Student about a newer app (Requirement 16.7, 16.9). Pure Dart.
import 'dart:convert';

import 'package:dwino_ai/core/remote_config/section_parsers.dart' show compareVersions;
import 'package:flutter/foundation.dart' show immutable;

/// A dismissible banner at most once per day when the installed version is below the recommended one.
bool shouldShowRecommendedUpdate({
  required String? installed,
  required String? recommended,
  required DateTime? lastShown,
  required DateTime now,
}) {
  if (installed == null || recommended == null) return false;
  if (compareVersions(installed, recommended) >= 0) return false;
  return lastShown == null || now.difference(lastShown) >= const Duration(days: 1);
}

/// The version and build number of a deployed web build, as written to `version.json` by `flutter build web`.
@immutable
class BuildIdentity {
  const BuildIdentity(this.version, this.buildNumber);

  final String version;
  final String buildNumber;

  @override
  bool operator ==(Object other) =>
      other is BuildIdentity && other.version == version && other.buildNumber == buildNumber;

  @override
  int get hashCode => Object.hash(version, buildNumber);

  @override
  String toString() => '$version+$buildNumber';
}

/// Parses the body of `version.json`. Null when it is not a version file (HTML fallback, empty, missing fields).
BuildIdentity? parseBuildIdentity(String body) {
  final Object? json;
  try {
    json = jsonDecode(body);
  } catch (_) {
    return null;
  }
  if (json is! Map) return null;
  final version = json['version'];
  final build = json['build_number'];
  if (version is! String || version.isEmpty) return null;
  final buildNumber = switch (build) {
    final String s when s.isNotEmpty => s,
    final int i => '$i',
    _ => null,
  };
  return buildNumber == null ? null : BuildIdentity(version, buildNumber);
}

/// Where the version file is read: the root of the `<base href>` (whatever the current route) with a cache buster.
Uri versionFileUrl(String baseUri, int millis) => Uri.parse(baseUri).resolve('version.json?t=$millis');

/// The web build running now is older than the deployed one. [baseline] is what the deployment looked like when the
/// page started, [latest] what it looks like now; either is null when it could not be read, which never prompts.
bool deployedBuildChanged(BuildIdentity? baseline, BuildIdentity? latest) =>
    baseline != null && latest != null && baseline != latest;
