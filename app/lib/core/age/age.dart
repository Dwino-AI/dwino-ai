// Pure age rules: no Flutter or Firebase imports. Shared test vectors live in `shared/age/vectors.json`.
import 'package:dwino_ai/core/remote_config/config_types.dart';

enum AgeBand {
  /// Below the Minimum_Age: no account (Requirement 5.3).
  belowMinimum,

  /// At or above the Minimum_Age and below the Consent_Age: parental consent needed (Requirement 5.4).
  minor,
  adult,
}

/// The youngest age the birth month and year allow, in UTC. The birthday is assumed to be the last day of the birth
/// month, so a user born in month M of year Y is N years old from the first day of month M+1 of year Y+N.
int youngestAge({required int birthYear, required int birthMonth, required DateTime now}) {
  final utc = now.toUtc();
  return utc.year - birthYear - (utc.month > birthMonth ? 0 : 1);
}

/// Whether the month is 1 to 12, the birth is not in the future and the age is at most [maxAge].
bool isValidBirth({required int birthYear, required int birthMonth, required DateTime now, int maxAge = 120}) {
  if (birthMonth < 1 || birthMonth > 12) return false;
  final utc = now.toUtc();
  if (birthYear > utc.year || (birthYear == utc.year && birthMonth > utc.month)) return false;
  return utc.year - birthYear <= maxAge;
}

AgeBand ageBand({
  required int birthYear,
  required int birthMonth,
  required DateTime now,
  required ConsentConfig config,
}) {
  final age = youngestAge(birthYear: birthYear, birthMonth: birthMonth, now: now);
  if (age < config.minimumAge) return AgeBand.belowMinimum;
  if (age < config.consentAge) return AgeBand.minor;
  return AgeBand.adult;
}
