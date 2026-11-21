# Observability: dashboards and alerts (Requirement 36.12)

Everything here uses data that is already collected: Analytics_Events (codes and buckets only), Crashlytics and the
Firestore ledger. Set the Firebase Analytics event-data retention to the shortest period (2 months) in the
Firebase console, Project settings, Data collection (Requirement 36.11).

| Signal | Source | Dashboard | Alert |
|--------|--------|-----------|-------|
| Settlement failures | `credit_settle` with `outcome` = `deferred` or `rejected`; `app_error` with `area` `ai_*` | Analytics custom report: daily count by `outcome` and `role` | `rejected` above 0 in a day, or `deferred` above 5 % of `credit_settle` for 2 days |
| Debited credits vs model usage | Ledger debits (operator script) vs Firebase AI Logic usage priced with `cfg_pricing` | `tools/operator`: `npm run anomaly:check` output per day | Script exits 1 when the ratio falls below `cfg_credits.anomalyRatioMin` (run daily from a scheduler) |
| Ledger anomalies | `limits:check` (Limits_Document drift); grants without a matching request (`grant_*` entries); `credit_preflight` `outcome` = `error` (Limits_Document missing) | Operator scripts; Analytics report of `credit_preflight` by `outcome` | `limits:check` exits 1; any `credit_preflight` `error` |
| Model fallback rate | `model_fallback` (`role`, `reason`) against `tutor_turn` | Analytics report: fallbacks per 100 turns by `role` and `reason` | Above 2 per 100 turns for a role over a day |
| Crash-free sessions | Crashlytics (Android, iOS, macOS); `app_error` on web | Crashlytics dashboard per platform and version | Crashlytics velocity alert, and a crash-free-users alert below **99 %** (Requirement 36.12) |

Notes:

- Users who refused crash reports (or minors without parental consent) send nothing, so the crash-free rate is the
  rate among consenting users. Usage statistics and crash reports are separate consents, so the two dashboards cover
  different populations.
- Every failed AI request carries its Request_Id in `app_error` and `credit_settle`, and the same id is the ledger
  entry id (`{requestId}:settle`), so a single request can be traced (Requirement 36.10).
- Analytics alerts are configured as Firebase Analytics custom insights or a BigQuery export with scheduled queries;
  both need the console and are listed here rather than in code.
