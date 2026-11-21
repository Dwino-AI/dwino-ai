# Dwino AI public beta: release notes (credits)

**Credits are accounted for by the app during the public beta.** Dwino AI does not run a credit-enforcing server yet.
The app debits credits itself under database rules (a balance can only go down, never below zero, only with a matching
ledger entry, within a maximum single charge and daily limits). **A modified version of the app can skip debits.**
We accept this for the beta and limit it in these ways:

- credits are never granted at sign-up; an operator grants them only after reviewing a credit request;
- App Check and the Firebase AI Logic per-user rate limits and project quota stay on;
- a daily report compares the model usage of the project with the credits that were debited and raises an alert when
  the ratio falls below the configured threshold.

A server that enforces credits replaces the client accounting in a later phase (Phase S). Until then the amount of
credits that an operator has granted is the most that unmodified or modified clients can use.

Buying credits is not available; it is shown as unavailable in the app until a payment provider exists.
