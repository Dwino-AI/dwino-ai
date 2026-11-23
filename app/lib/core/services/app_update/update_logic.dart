// When to tell the Student about a newer app (Requirement 16.7, 16.9). Pure Dart.
import 'package:dwino_ai/core/remote_config/section_parsers.dart' show compareVersions;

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

/// The web build running now is older than the deployed one. [baseline] is what the deployment looked like when the
/// page started, [latest] what it looks like now; either is null when it could not be read, which never prompts.
bool deployedBuildChanged(String? baseline, String? latest) => baseline != null && latest != null && baseline != latest;
