# Operator tools

Scripts that use the Firebase Admin SDK, so they run outside the Security_Rules. They need application default
credentials for the flavor's project (`gcloud auth application-default login`) and Node 22.
With `FIRESTORE_EMULATOR_HOST` set they talk to the emulator instead.

| Flavor | Project |
|--------|---------|
| `dev` | `[your_project_id]-dev` |
| `staging` | `[your_project_id]-staging` |
| `production` | `[your_project_id]` |

## Limits_Document (`config/credits`)

The Security_Rules bound every debit with this document. It mirrors Remote_Config:

| Field | Value |
|-------|-------|
| `maxEntryMicro` | `ceil(maxReservationMicro × (100 + overrunCapPct) / 100) × 4` from `cfg_credits` (one entry settles a whole turn) |
| `dailyRequests` | `dailyRequestsPerUser` from `cfg_limits` |
| `dailySpendMicro` | chosen by the operator per flavor (Remote_Config has no counterpart); at least `maxEntryMicro` |

If you don't want to use bun, you can run npm install and replace bun run with npm run.

**Procedure when `cfg_credits.maxReservationMicro`, `cfg_credits.overrunCapPct` or `cfg_limits.dailyRequestsPerUser` change**

1. Raise the Limits_Document first when a value grows, and lower it after the new Remote_Config is published when a
   value shrinks. A client that holds a larger `maxCost` than the document allows cannot settle.
2. `bun run limits:seed -- --flavor <flavor> --daily-spend-micro <n> [--dry-run]` writes the document from the
   published Remote_Config template (`--from-defaults` uses the values bundled with the app).
3. `bun run limits:check -- --flavor <flavor>` compares the stored document with Remote_Config and exits with 1 on a
   difference. Run it after every Remote_Config publish and before every release.

## Beta fraud monitoring

A modified app can skip debits during the public beta (see `docs/release-notes/public-beta.md`). The daily report
compares what the project's model usage is worth with the credits that the ledgers debited:

1. Export the day's Firebase AI Logic usage (token counts per model from Cloud Monitoring or the billing export) and
   price it with the `cfg_pricing` Price_Table into micro-credits. Write one `YYYY-MM-DD,micro-credits` line per UTC
   day into a file, for example `usage.csv`.
2. `bun run anomaly:check -- --flavor production --usage usage.csv` sums the debits of each day across every
   Workspace (collection-group query on `ledger`, index declared in `firestore.indexes.json`), divides them by the
   usage and prints one line per day. It exits with 1 when a day's ratio is below `anomalyRatioMin` of `cfg_credits`
   (`--from-defaults` reads the bundled value instead of the published template).
3. Run it from a scheduler (cron, Cloud Scheduler job, CI schedule) and alert on a non-zero exit. A day without usage
   never alerts.

A low ratio means credits are used without being debited: look at the day's ledger entries per workspace, then at
the accounts that were granted credits (`creditRequests`, ledger entries with reason `grant_*`) before deciding to
suspend or reduce them.

## Credit requests and grants

Credits enter a workspace only through these commands (Requirement 53). Amounts are given in credits (up to six
decimals) and stored in micro-credits.

```sh
bun run credits -- list    --flavor production                      # pending requests, oldest first
bun run credits -- approve --flavor production --workspace p-<uid> --credits 5 --attempt 1 [--note "Welcome"]
bun run credits -- reject  --flavor production --workspace p-<uid> --attempt 1 --note "Tell us how you will use it"
bun run credits -- grant   --flavor production --workspace <wid> --credits 2 --reason grant_promo --id spring-2026
```

- **approve** raises the balance, writes the ledger entry `cr-{workspaceId}-{attempt}:grant` (type `grant`, reason
  `grant_request`, actor `operator`) and marks the request approved with `grantedMicro`, in one transaction. Running
  it again for the same attempt changes nothing. Pass `--attempt` from the list, so a resubmission that arrived in the
  meantime is not approved by mistake.
- **reject** sets the status and the optional note (shown to the user). The user can then submit again, which starts
  the next attempt.
- **grant** gives credits outside a request: `grant_promo`, `grant_adjustment`, `grant_teacher` (Teacher_Workspace
  allocation) or `grant_purchase`. `--id` makes it idempotent: the entry is `op-{id}:grant`, so running the same
  command twice grants once.

`bun run test:emulator` runs these against the Firestore emulator.
