# Operator tools

Scripts that use the Firebase Admin SDK, so they run outside the Security_Rules. They need application default
credentials for the flavor's project (`gcloud auth application-default login`) and Node 22.
With `FIRESTORE_EMULATOR_HOST` set they talk to the emulator instead.

| Flavor | Project |
|--------|---------|
| `dev` | `dwino-ai-dev` |
| `staging` | `dwino-ai-staging` |
| `production` | `dwino-ai` |

## Limits_Document (`config/credits`)

The Security_Rules bound every debit with this document. It mirrors Remote_Config:

| Field | Value |
|-------|-------|
| `maxEntryMicro` | `ceil(maxReservationMicro × (100 + overrunCapPct) / 100)` from `cfg_credits` |
| `dailyRequests` | `dailyRequestsPerUser` from `cfg_limits` |
| `dailySpendMicro` | chosen by the operator per flavor (Remote_Config has no counterpart); at least `maxEntryMicro` |

**Procedure when `cfg_credits.maxReservationMicro`, `cfg_credits.overrunCapPct` or `cfg_limits.dailyRequestsPerUser` change**

1. Raise the Limits_Document first when a value grows, and lower it after the new Remote_Config is published when a
   value shrinks. A client that holds a larger `maxCost` than the document allows cannot settle.
2. `npm run limits:seed -- --flavor <flavor> --daily-spend-micro <n> [--dry-run]` writes the document from the
   published Remote_Config template (`--from-defaults` uses the values bundled with the app).
3. `npm run limits:check -- --flavor <flavor>` compares the stored document with Remote_Config and exits with 1 on a
   difference. Run it after every Remote_Config publish and before every release.
