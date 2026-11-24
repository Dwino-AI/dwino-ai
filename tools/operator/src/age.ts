// Month-aware age rules. Mirrors app/lib/core/age/age.dart; both pass shared/age/vectors.json.
// The Privileged_Backend imports this for the invite redemption (Requirement 44 criterion 8) and credit requests.

export type AgeBand = 'belowMinimum' | 'minor' | 'adult';

/**
 * Youngest age the birth month and year allow, in UTC. The birthday is assumed to be the last day of the birth
 * month, so a user born in month M of year Y is N years old from the first day of month M+1 of year Y+N.
 */
export function youngestAge(birthYear: number, birthMonth: number, now: Date): number {
  return now.getUTCFullYear() - birthYear - (now.getUTCMonth() + 1 > birthMonth ? 0 : 1);
}

/** Whether the month is an integer 1 to 12, the birth is not in the future and the age is at most `maxAge`. */
export function isValidBirth(birthYear: number, birthMonth: number, now: Date, maxAge = 120): boolean {
  if (!Number.isInteger(birthYear) || !Number.isInteger(birthMonth) || birthMonth < 1 || birthMonth > 12) return false;
  const year = now.getUTCFullYear();
  const month = now.getUTCMonth() + 1;
  if (birthYear > year || (birthYear === year && birthMonth > month)) return false;
  return year - birthYear <= maxAge;
}

export function ageBand(
  birthYear: number,
  birthMonth: number,
  now: Date,
  config: { minimumAge: number; consentAge: number },
): AgeBand {
  const age = youngestAge(birthYear, birthMonth, now);
  if (age < config.minimumAge) return 'belowMinimum';
  if (age < config.consentAge) return 'minor';
  return 'adult';
}
